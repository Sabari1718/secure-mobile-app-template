const path = require('node:path');
require('dotenv').config();

/**
 * Resolves the database file path, handling persistent disk mounts (e.g. Render /var/data).
 *
 * @param {string|undefined} inputPath
 * @returns {string} Absolute path to the SQLite database file
 */
function resolveDatabasePath(inputPath) {
  const defaultRelative = './data/secure_location.db';
  const target = (inputPath || '').trim() || defaultRelative;

  let resolved = target;
  // If target looks like a directory (or doesn't have a file extension), append filename
  if (
    resolved.endsWith('/') ||
    resolved.endsWith('\\') ||
    (!resolved.endsWith('.db') && !resolved.endsWith('.sqlite'))
  ) {
    resolved = path.join(resolved, 'secure_location.db');
  }

  // Resolve absolute vs relative to project root
  if (path.isAbsolute(resolved)) {
    return path.normalize(resolved);
  }

  return path.resolve(__dirname, '..', resolved);
}

const config = {
  // Render automatically assigns PORT (e.g. 10000). Host must be 0.0.0.0 in containerized/cloud environments.
  port: parseInt(process.env.PORT || '3000', 10),
  host: process.env.HOST || '0.0.0.0',

  // Persistent disk path configuration (supports DB_PATH or DATABASE_PATH)
  databasePath: resolveDatabasePath(
    process.env.DB_PATH || process.env.DATABASE_PATH
  ),

  // Admin authentication key for protecting administrative endpoints
  adminApiKey: (process.env.ADMIN_API_KEY || '').trim(),

  // Allowed CORS origins (e.g. '*' or 'https://my-app.onrender.com,https://dashboard.example.com')
  corsOrigin: process.env.CORS_ORIGIN || '*',

  // Geofence defaults
  defaultRadiusMeters: parseFloat(process.env.DEFAULT_RADIUS_METERS || '200'),
  tempAccessDurationMinutes: parseInt(
    process.env.TEMP_ACCESS_DURATION_MINUTES || '60',
    10
  ),
  sessionValidityMinutes: parseInt(
    process.env.SESSION_VALIDITY_MINUTES || '60',
    10
  ),

  // Whitelisted application IDs
  allowedAppIds: (
    process.env.ALLOWED_APP_IDS ||
    'SECURE_APP,SECURE_BANKING_APP_V1,SECURE_WEB_PORTAL'
  )
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean),

  // Environment mode
  nodeEnv: process.env.NODE_ENV || 'development',
  isProduction: process.env.NODE_ENV === 'production',
};

module.exports = config;
