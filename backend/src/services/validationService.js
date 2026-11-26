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
    const { user_id, mobile_id, app_id, latitude, longitude } = payload;

    if (!user_id || typeof user_id !== 'string' || user_id.trim() === '') {
      return { isValid: false, error: 'Missing or invalid "user_id" in request payload.' };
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

    // App ID whitelist check
    if (!config.allowedAppIds.includes(app_id)) {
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
    const user = db
      .prepare('SELECT user_id, full_name, is_active FROM users WHERE user_id = ?')
      .get(userId);

    if (!user) {
      return {
        isAuthorized: false,
        reason: `User ID "${userId}" is not recognized by the security gateway.`,
        errorCode: 'USER_NOT_FOUND',
      };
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
