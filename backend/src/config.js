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
  if (
    resolved.endsWith('/') ||
    resolved.endsWith('\\') ||
    (!resolved.endsWith('.db') && !resolved.endsWith('.sqlite'))
  ) {
    resolved = path.join(resolved, 'secure_location.db');
  }

  if (path.isAbsolute(resolved)) {
    return path.normalize(resolved);
  }

  return path.resolve(__dirname, '..', resolved);
}

const config = {
  port: parseInt(process.env.PORT || '3000', 10),
  host: process.env.HOST || '0.0.0.0',
  databasePath: resolveDatabasePath(
    process.env.DB_PATH || process.env.DATABASE_PATH
  ),
  adminApiKey: (process.env.ADMIN_API_KEY || '').trim(),
  corsOrigin: process.env.CORS_ORIGIN || '*',
  defaultRadiusMeters: parseFloat(process.env.DEFAULT_RADIUS_METERS || '200'),
  tempAccessDurationMinutes: parseInt(
    process.env.TEMP_ACCESS_DURATION_MINUTES || '60',
    10
  ),
  sessionValidityMinutes: parseInt(
    process.env.SESSION_VALIDITY_MINUTES || '60',
    10
  ),
  allowedAppIds: (
    process.env.ALLOWED_APP_IDS ||
    'SECURE_APP,SECURE_BANKING_APP_V1,SECURE_WEB_PORTAL,SECUREAPP-44735'
  )
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean),
  // Production MariaDB / MySQL Configuration
  dbType: process.env.DB_TYPE || 'sqlite',
  dbHost: process.env.DB_HOST || 'localhost',
  dbPort: parseInt(process.env.DB_PORT || '3306', 10),
  dbName: process.env.DB_NAME || 'circuitpointcarecom_secureapp',
  dbUser: process.env.DB_USER || 'circuitpointcarecom_secureapp',
  dbPassword: process.env.DB_PASSWORD || 'secureapp@123',
  baseUrl: process.env.BASE_URL || 'https://secureapp.circuitpointcare.com',

  nodeEnv: process.env.NODE_ENV || 'development',
  isProduction: process.env.NODE_ENV === 'production',
};

module.exports = config;
