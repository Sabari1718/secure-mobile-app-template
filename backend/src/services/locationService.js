const db = require('../database');
const config = require('../config');
const { calculateDistanceMeters } = require('../utils/distance');
const validationService = require('./validationService');
const auditService = require('./auditService');
const { processUserToken } = require('./tokenService');

/**
 * Core business service evaluating geofence proximity, temporary access,
 * and session validity.
 */
class LocationService {
  /**
   * Evaluates the incoming location payload against active authorized geofences
   * and temporary approval grants.
   */
  async verifyLocation(payload, context = {}) {
    const user_id = payload.user_main_id || payload.user_id;
    const mobile_id = payload.mobile_id;
    const app_id = payload.app_id || 'SECUREAPP-44735';
    const {
      latitude,
      longitude,
      accuracy,
      timestamp: clientTimestamp,
    } = payload;

    const { ipAddress = null, userAgent = null } = context;

    // Step 1: Validate payload structure
    const payloadValidation = validationService.validatePayload(payload);
    if (!payloadValidation.isValid) {
      auditService.logVerification({
        userId: user_id || 'UNKNOWN',
        mobileId: mobile_id || 'UNKNOWN',
        appId: app_id || 'UNKNOWN',
        latitude: latitude || 0,
        longitude: longitude || 0,
        accuracy,
        clientTimestamp,
        accessGranted: false,
        locationVerified: false,
        failureReason: payloadValidation.error,
        ipAddress,
        userAgent,
      });

      return {
        status: 400,
        body: {
          success: false,
          location_verified: false,
          access_granted: false,
          message: payloadValidation.error,
          error_code: 'INVALID_PAYLOAD',
        },
      };
    }

    // Step 2: Validate User and Device Hardware Binding
    const bindingValidation = validationService.validateDeviceBinding(
      user_id,
      mobile_id
    );

    if (!bindingValidation.isAuthorized) {
      auditService.logVerification({
        userId: user_id,
        mobileId: mobile_id,
        appId: app_id,
        latitude,
        longitude,
        accuracy,
        clientTimestamp,
        accessGranted: false,
        locationVerified: false,
        failureReason: bindingValidation.reason,
        ipAddress,
        userAgent,
      });

      return {
        status: 403,
        body: {
          success: false,
          location_verified: false,
          access_granted: false,
          message: bindingValidation.reason,
          error_code: bindingValidation.errorCode,
        },
      };
    }

    // Step 3: Check permanent authorized location geofences
    const activeLocations = db
      .prepare(
        'SELECT id, name, code, latitude, longitude, radius_meters FROM authorized_locations WHERE is_active = 1'
      )
      .all();

    let closestLocation = null;
    let minDistance = Infinity;
    let matchedPermanentZone = null;

    for (const loc of activeLocations) {
      const distance = calculateDistanceMeters(
        latitude,
        longitude,
        loc.latitude,
        loc.longitude
      );

      if (distance < minDistance) {
        minDistance = distance;
        closestLocation = loc;
      }

      if (distance <= loc.radius_meters) {
        matchedPermanentZone = {
          ...loc,
          distance,
        };
        break; // Found matching zone
      }
    }

    // If within a permanent zone, grant immediate access
    if (matchedPermanentZone) {
      const validUntil = new Date(
        Date.now() + config.sessionValidityMinutes * 60 * 1000
      ).toISOString();

      let tokenRecord = null;
      try {
        const tokenRes = processUserToken({
          userId: user_id,
          appId: app_id,
          appName: 'Secure Mobile App',
          mobileId: mobile_id,
          forceRegenerate: true,
        });
        tokenRecord = tokenRes.tokenRecord;
      } catch (tokenErr) {}

      const auditId = auditService.logVerification({
        userId: user_id,
        mobileId: mobile_id,
        appId: app_id,
        latitude,
        longitude,
        accuracy,
        clientTimestamp,
        accessGranted: true,
        locationVerified: true,
        matchedLocationName: matchedPermanentZone.name,
        calculatedDistanceMeters: matchedPermanentZone.distance,
        accessType: 'PERMANENT_ZONE',
        ipAddress,
        userAgent,
      });

      return {
        status: 200,
        body: {
          success: true,
          location_verified: true,
          access_granted: true,
          message: `Location verified within authorized perimeter: ${matchedPermanentZone.name}`,
          location_name: matchedPermanentZone.name,
          distance: matchedPermanentZone.distance,
          access_type: 'PERMANENT_ZONE',
          validity: `Valid for ${config.sessionValidityMinutes} minutes`,
          valid_until: validUntil,
          audit_id: auditId,
          user_id: user_id,
          user_main_id: user_id,
          mobile_id: mobile_id,
          app_id: app_id,
          token: tokenRecord ? (tokenRecord.user_token || tokenRecord.token) : null,
          userToken: tokenRecord ? (tokenRecord.user_token || tokenRecord.token) : null,
          user_token: tokenRecord ? (tokenRecord.user_token || tokenRecord.token) : null,
          login_count: tokenRecord ? tokenRecord.login_count : undefined,
          loginCount: tokenRecord ? tokenRecord.login_count : undefined,
        },
      };
    }

    // Step 4: Check temporary access approvals with active 60-minute expiry
    const nowIso = new Date().toISOString();
    const activeTempGrants = db
      .prepare(`
        SELECT id, latitude, longitude, radius_meters, reason, expires_at
        FROM temporary_access
        WHERE user_id = ? AND mobile_id = ? AND is_revoked = 0 AND expires_at > ?
        ORDER BY id DESC
      `)
      .all(user_id, mobile_id, nowIso);

    for (const tempGrant of activeTempGrants) {
      const distance = calculateDistanceMeters(
        latitude,
        longitude,
        tempGrant.latitude,
        tempGrant.longitude
      );

      if (distance <= tempGrant.radius_meters) {
        // Calculate remaining minutes
        const remainingMinutes = Math.max(
          1,
          Math.round(
            (new Date(tempGrant.expires_at).getTime() - Date.now()) / (60 * 1000)
          )
        );

        const auditId = auditService.logVerification({
          userId: user_id,
          mobileId: mobile_id,
          appId: app_id,
          latitude,
          longitude,
          accuracy,
          clientTimestamp,
          accessGranted: true,
          locationVerified: true,
          matchedLocationName: `Temporary Approved Location (${tempGrant.reason})`,
          calculatedDistanceMeters: distance,
          accessType: 'TEMPORARY_ACCESS',
          ipAddress,
          userAgent,
        });

        return {
          status: 200,
          body: {
            success: true,
            location_verified: true,
            access_granted: true,
            message: `Temporary location authorization granted. Reason: ${tempGrant.reason}`,
            location_name: `Temporary Authorized Site (${tempGrant.reason})`,
            distance,
            access_type: 'TEMPORARY_ACCESS',
            validity: `Valid for remaining ${remainingMinutes} minutes`,
            valid_until: tempGrant.expires_at,
            audit_id: auditId,
          },
        };
      }
    }

    // Step 5: Neither permanent zone nor temporary access matched -> DENIED
    const failureMessage = closestLocation
      ? `Geofence violation: Device is ${minDistance} meters away from nearest authorized perimeter "${closestLocation.name}" (allowed radius: ${closestLocation.radius_meters}m).`
      : 'Geofence violation: No authorized locations in proximity.';

    const auditId = auditService.logVerification({
      userId: user_id,
      mobileId: mobile_id,
      appId: app_id,
      latitude,
      longitude,
      accuracy,
      clientTimestamp,
      accessGranted: false,
      locationVerified: false,
      matchedLocationName: closestLocation ? closestLocation.name : null,
      calculatedDistanceMeters: minDistance !== Infinity ? minDistance : null,
      failureReason: failureMessage,
      ipAddress,
      userAgent,
    });

    return {
      status: 403,
      body: {
        success: false,
        location_verified: false,
        access_granted: false,
        message: failureMessage,
        location_name: closestLocation ? closestLocation.name : null,
        distance: minDistance !== Infinity ? minDistance : null,
        error_code: 'OUT_OF_GEOFENCE',
        audit_id: auditId,
      },
    };
  }

  /**
   * Grants temporary location access for a user and device with a 60-minute expiry.
   */
  grantTemporaryAccess({
    userId,
    mobileId,
    latitude,
    longitude,
    radiusMeters = 300,
    reason = 'On-site client audit / Field inspection',
    durationMinutes = config.tempAccessDurationMinutes,
  }) {
    const grantedAt = new Date();
    const expiresAt = new Date(
      grantedAt.getTime() + durationMinutes * 60 * 1000
    );

    const stmt = db.prepare(`
      INSERT INTO temporary_access (
        user_id,
        mobile_id,
        latitude,
        longitude,
        radius_meters,
        reason,
        granted_at,
        expires_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    `);

    const result = stmt.run(
      userId,
      mobileId,
      latitude,
      longitude,
      radiusMeters,
      reason,
      grantedAt.toISOString(),
      expiresAt.toISOString()
    );

    return {
      id: result.lastInsertRowid,
      user_id: userId,
      mobile_id: mobileId,
      latitude,
      longitude,
      radius_meters: radiusMeters,
      reason,
      granted_at: grantedAt.toISOString(),
      expires_at: expiresAt.toISOString(),
      duration_minutes: durationMinutes,
    };
  }
}

module.exports = new LocationService();
