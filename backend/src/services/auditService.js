const db = require('../database');

/**
 * Audit service logging all location verification attempts and telemetry.
 */
class AuditService {
  /**
   * Logs a verification attempt.
   */
  logVerification({
    userId,
    mobileId,
    appId,
    latitude,
    longitude,
    accuracy,
    clientTimestamp,
    accessGranted,
    locationVerified,
    matchedLocationName,
    calculatedDistanceMeters,
    accessType,
    failureReason,
    ipAddress,
    userAgent,
  }) {
    try {
      const stmt = db.prepare(`
        INSERT INTO verification_logs (
          user_id,
          mobile_id,
          app_id,
          latitude,
          longitude,
          accuracy,
          client_timestamp,
          access_granted,
          location_verified,
          matched_location_name,
          calculated_distance_meters,
          access_type,
          failure_reason,
          ip_address,
          user_agent
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `);

      const result = stmt.run(
        userId,
        mobileId,
        appId,
        latitude,
        longitude,
        accuracy !== undefined ? accuracy : null,
        clientTimestamp || null,
        accessGranted ? 1 : 0,
        locationVerified ? 1 : 0,
        matchedLocationName || null,
        calculatedDistanceMeters !== undefined ? calculatedDistanceMeters : null,
        accessType || null,
        failureReason || null,
        ipAddress || null,
        userAgent || null
      );

      return result.lastInsertRowid;
    } catch (err) {
      console.error('Failed to write audit log entry:', err);
      return null;
    }
  }

  /**
   * Retrieves recent audit logs with pagination and optional user filtering.
   */
  getLogs({ limit = 50, offset = 0, userId = null } = {}) {
    let sql = 'SELECT * FROM verification_logs';
    const params = [];

    if (userId) {
      sql += ' WHERE user_id = ?';
      params.push(userId);
    }

    sql += ' ORDER BY id DESC LIMIT ? OFFSET ?';
    params.push(limit, offset);

    return db.prepare(sql).all(...params);
  }
}

module.exports = new AuditService();
