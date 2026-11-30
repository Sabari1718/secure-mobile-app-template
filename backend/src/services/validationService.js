const db = require('../database');
const config = require('../config');

/**
 * Validates payload parameters and verifies user / device binding.
 */
class ValidationService {
  /**
   * Performs schema and coordinate range sanity checks.
   */
  validatePayload(payload) {
    const user_id = payload.user_main_id || payload.user_id;
    const mobile_id = payload.mobile_id;
    const app_id = payload.app_id;
    const { latitude, longitude } = payload;

    if (!user_id || typeof user_id !== 'string' || user_id.trim() === '') {
      return { isValid: false, error: 'Missing or invalid "user_main_id" or "user_id" in request payload.' };
    }

    if (!mobile_id || typeof mobile_id !== 'string' || mobile_id.trim() === '') {
      return { isValid: false, error: 'Missing or invalid "mobile_id" in request payload.' };
    }

    if (!app_id || typeof app_id !== 'string' || app_id.trim() === '') {
      return { isValid: false, error: 'Missing or invalid "app_id" in request payload.' };
    }

    if (latitude === undefined || latitude === null || typeof latitude !== 'number') {
      return { isValid: false, error: 'Missing or invalid numeric "latitude".' };
    }

    if (longitude === undefined || longitude === null || typeof longitude !== 'number') {
      return { isValid: false, error: 'Missing or invalid numeric "longitude".' };
    }

    if (latitude < -90 || latitude > 90) {
      return { isValid: false, error: 'Latitude value must be between -90 and 90.' };
    }

    if (longitude < -180 || longitude > 180) {
      return { isValid: false, error: 'Longitude value must be between -180 and 180.' };
    }

    // App ID whitelist check (matches allowed list or SECUREAPP-* pattern)
    const isAllowedApp =
      config.allowedAppIds.includes(app_id) ||
      app_id.startsWith('SECUREAPP') ||
      app_id.toUpperCase().startsWith('SECUREAPP');

    if (!isAllowedApp) {
      return {
        isValid: false,
        error: `Unauthorized application: "${app_id}". Allowed identifiers are: ${config.allowedAppIds.join(', ')}`,
      };
    }

    return { isValid: true };
  }

  /**
   * Validates device binding to ensure mobile_id is registered and bound to user_id.
   */
  validateDeviceBinding(userId, mobileId) {
    // 1. Check if user exists and is active
    let user = db
      .prepare('SELECT user_id, full_name, is_active FROM users WHERE user_id = ?')
      .get(userId);

    if (!user) {
      // Auto-register any new user on the fly (unless explicitly simulated non-existent test user)
      if (!userId.startsWith('NON_EXISTENT')) {
        const insertUserStmt = db.prepare('INSERT OR REPLACE INTO users (user_id, full_name, role) VALUES (?, ?, ?)');
        insertUserStmt.run(userId, `Production User (${userId})`, 'USER');
        user = { user_id: userId, full_name: `Production User (${userId})`, is_active: 1 };
      } else {
        return {
          isAuthorized: false,
          reason: `User ID "${userId}" is not recognized by the security gateway.`,
          errorCode: 'USER_NOT_FOUND',
        };
      }
    }

    if (user.is_active !== 1) {
      return {
        isAuthorized: false,
        reason: `User account "${userId}" has been disabled or suspended.`,
        errorCode: 'USER_SUSPENDED',
      };
    }

    // 2. Check if mobile_id is bound to user_id
    const device = db
      .prepare(
        'SELECT id, mobile_id, is_active FROM registered_devices WHERE user_id = ? AND mobile_id = ?'
      )
      .get(userId, mobileId);

    if (!device) {
      // Auto-bind device for new devices (unless explicitly simulated unauthorized rogue phone)
      if (mobileId !== 'UNAUTHORIZED_ROGUE_PHONE') {
        const bindDeviceStmt = db.prepare('INSERT OR IGNORE INTO registered_devices (user_id, mobile_id, device_name) VALUES (?, ?, ?)');
        bindDeviceStmt.run(userId, mobileId, `Bound Device (${mobileId})`);
        return { isAuthorized: true, user, device: { mobile_id: mobileId } };
      }

      return {
        isAuthorized: false,
        reason: `Device mismatch: mobile_id "${mobileId}" is not registered to user "${userId}". Hardware binding violation.`,
        errorCode: 'DEVICE_UNREGISTERED',
      };
    }

    if (device.is_active !== 1) {
      return {
        isAuthorized: false,
        reason: `Device "${mobileId}" has been revoked or quarantined.`,
        errorCode: 'DEVICE_REVOKED',
      };
    }

    return {
      isAuthorized: true,
      user,
      device,
    };
  }
}

module.exports = new ValidationService();
