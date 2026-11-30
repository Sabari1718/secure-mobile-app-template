const path = require('node:path');
const fs = require('node:fs');
const express = require('express');
const cors = require('cors');
const config = require('./config');
const { pingDatabase } = require('./database');
const locationRoutes = require('./routes/locationRoutes');

const app = express();

// Trust reverse proxies (such as Render Cloudflare / Load Balancers)
app.set('trust proxy', 1);

// Security Headers Middleware
app.use((req, res, next) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('X-XSS-Protection', '1; mode=block');
  if (config.isProduction) {
    res.setHeader(
      'Strict-Transport-Security',
      'max-age=31536000; includeSubDomains'
    );
  }
  next();
});

// Configure CORS for Mobile (Flutter) and Web App clients
const corsOrigins =
  config.corsOrigin === '*'
    ? '*'
    : config.corsOrigin.split(',').map((o) => o.trim());

app.use(
  cors({
    origin: corsOrigins,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    allowedHeaders: [
      'Content-Type',
      'Authorization',
      'X-App-Id',
      'X-Client-Platform',
      'X-Admin-Api-Key',
    ],
  })
);

// Middleware: Body parsing
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Request logging middleware
app.use((req, res, next) => {
  const start = Date.now();
  res.on('finish', () => {
    const duration = Date.now() - start;
    console.log(
      `[${new Date().toISOString()}] ${req.method} ${req.originalUrl} - ${res.statusCode} (${duration}ms)`
    );
  });
  next();
});

// Deployment Health Check Endpoint for Render
app.get('/health', (req, res) => {
  const isDbHealthy = pingDatabase();
  if (isDbHealthy) {
    return res.status(200).json({
      status: 'HEALTHY',
      database: 'CONNECTED',
      service: 'Secure Location Verification Gateway',
      environment: config.nodeEnv,
      timestamp: new Date().toISOString(),
      uptime_seconds: Math.floor(process.uptime()),
      version: '1.0.0',
    });
  }

  return res.status(503).json({
    status: 'UNHEALTHY',
    database: 'DISCONNECTED',
    service: 'Secure Location Verification Gateway',
    timestamp: new Date().toISOString(),
  });
});

// IP Perimeter Verification & Diagnostics
const { ipWhitelistMiddleware, getClientIp, isAuthorizedIp } = require('./middleware/ipWhitelistMiddleware');

app.get('/api/network/ip-check', (req, res) => {
  const clientIp = getClientIp(req);
  res.json({
    success: true,
    client_ip: clientIp,
    is_authorized: isAuthorizedIp(clientIp),
    authorized_ip: '192.168.0.114',
  });
});

// Enforce Corporate IP Perimeter Middleware
app.use(ipWhitelistMiddleware);

// Mount Location Routes
app.use('/api/location', locationRoutes);

// Mount Automated Token Generation, Inbound Login, Webhook & Manual Resend Routes
const loginWebhookRoutes = require('./routes/loginWebhookRoutes');
app.use('/api', loginWebhookRoutes);

// Mount User Token Management Routes (supports GET, POST, PUT, PATCH, DELETE)
const tokenRoutes = require('./routes/tokenRoutes');
app.use('/api/token', tokenRoutes);
app.use('/api/auth/token', tokenRoutes);

// Serve Frontend Web Portal Application
const frontendPath = path.resolve(__dirname, '..', '..', 'frontend');
if (fs.existsSync(frontendPath)) {
  app.use(express.static(frontendPath));
  app.get('/', (req, res) => {
    res.sendFile(path.join(frontendPath, 'index.html'));
  });
}

// 404 Handler
app.use((req, res) => {
  res.status(404).json({
    success: false,
    message: `Endpoint "${req.method} ${req.path}" not found.`,
    error_code: 'NOT_FOUND',
  });
});

// Centralized Error Handler
app.use((err, req, res, _next) => {
  console.error('[Unhandled Server Error]:', err);
  res.status(500).json({
    success: false,
    message: 'An unexpected internal server error occurred.',
    details: config.isProduction ? undefined : err.message,
  });
});

// Start Server listening on 0.0.0.0 and process.env.PORT
if (require.main === module) {
  const { startRetryWorker } = require('./workers/retryWorker');

  app.listen(config.port, config.host, () => {
    console.log('====================================================');
    console.log('   SECURE LOCATION VERIFICATION REST API GATEWAY   ');
    console.log('====================================================');
    console.log(` Environment      : ${config.nodeEnv}`);
    console.log(` Listening on     : http://${config.host}:${config.port}`);
    console.log(` Database Path    : ${config.databasePath}`);
    console.log(` Health Check     : /health`);
    console.log(` Admin Auth       : ${config.adminApiKey ? 'ACTIVE (Configured)' : 'DEV FALLBACK / UNSET'}`);
    console.log('====================================================');

    // Start background webhook delivery retry worker
    startRetryWorker();
  });
}

module.exports = app;
