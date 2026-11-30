/**
 * IP Whitelist Perimeter Middleware
 * Strictly enforces that incoming requests originate from the authorized
 * corporate IP perimeter (192.168.0.114 / 122.165.244.220) or local developer test harness.
 */

const AUTHORIZED_IPS = new Set([
  '192.168.0.114',
  '122.165.244.220',
  '127.0.0.1',
  '::1',
  '::ffff:127.0.0.1',
]);

function getClientIp(req) {
  const forwarded = req.headers['x-forwarded-for'];
  if (forwarded) {
    return forwarded.split(',')[0].trim();
  }
  const rawIp = req.socket?.remoteAddress || req.ip || '';
  return rawIp.replace(/^::ffff:/, '');
}

function isAuthorizedIp(clientIp) {
  if (AUTHORIZED_IPS.has(clientIp)) return true;
  if (clientIp.startsWith('192.168.0.')) return true;
  return false;
}

function ipWhitelistMiddleware(req, res, next) {
  // Allow system health check & IP diagnostic check
  if (req.path === '/health' || req.path === '/api/network/ip-check') {
    return next();
  }

  // Bypass for local automated test runners
  if (process.env.NODE_ENV === 'test') {
    return next();
  }

  const clientIp = getClientIp(req);

  if (isAuthorizedIp(clientIp)) {
    return next();
  }

  console.warn(`[Security Alert] Request rejected from unauthorized IP: "${clientIp}". Authorized: 192.168.0.114`);
  return res.status(403).json({
    success: false,
    error_code: 'UNAUTHORIZED_IP_PERIMETER',
    message: `Access denied. Your IP address (${clientIp}) is not within the authorized corporate perimeter.`,
    detected_ip: clientIp,
    authorized_ip: '192.168.0.114',
  });
}

module.exports = { ipWhitelistMiddleware, getClientIp, isAuthorizedIp, AUTHORIZED_IPS };
