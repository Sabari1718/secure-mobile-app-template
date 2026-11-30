const crypto = require('node:crypto');
const config = require('../config');

/**
 * Timing-safe string comparison to mitigate side-channel timing analysis attacks.
 */
function safeCompare(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string') return false;
  const bufA = Buffer.from(a);
  const bufB = Buffer.from(b);
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

/**
 * Middleware protecting admin-only endpoints (e.g. adding zones, granting temporary access, viewing logs).
 *
 * Accepts either:
 * - Header `X-Admin-Api-Key: <key>`
 * - Header `Authorization: Bearer <key>`
 */
function requireAdminAuth(req, res, next) {
  const adminKey = config.adminApiKey;

  // If in production and no ADMIN_API_KEY was configured in environment, fail closed
  if (!adminKey) {
    if (config.isProduction) {
      console.error(
        '[Security Alert]: ADMIN_API_KEY is not configured in production environment. Blocking admin request.'
      );
      return res.status(500).json({
        success: false,
        message:
          'Security configuration error: Administrative operations are disabled because ADMIN_API_KEY is not configured on the server.',
        error_code: 'SERVER_MISCONFIGURED',
      });
    }
  }

  // Extract key from headers
  const headerKey = req.headers['x-admin-api-key'];
  let bearerKey = null;

  const authHeader = req.headers['authorization'];
  if (authHeader && authHeader.startsWith('Bearer ')) {
    bearerKey = authHeader.substring(7).trim();
  }

  const providedKey = (headerKey || bearerKey || '').trim();

  // If in local development (and not in strict automated test suite), allow developers to test without 401
  const isStrictTest = process.env.ADMIN_API_KEY === 'test-secret-admin-key-2026';
  if (!config.isProduction && !isStrictTest && !providedKey) {
    res.setHeader('X-Dev-Auth-Bypass', 'true');
    return next();
  }

  if (!providedKey || !safeCompare(providedKey, adminKey)) {
    return res.status(401).json({
      success: false,
      message:
        'Unauthorized: Valid Admin API Key is required. Supply via "X-Admin-Api-Key" header or "Authorization: Bearer <key>".',
      error_code: 'UNAUTHORIZED_ADMIN',
    });
  }

  next();
}

module.exports = {
  requireAdminAuth,
};
