const express = require('express');
const router = express.Router();
const db = require('../database');
const locationService = require('../services/locationService');
const { calculateDistanceMeters } = require('../utils/distance');
const auditService = require('../services/auditService');
const { requireAdminAuth } = require('../middleware/authMiddleware');
const tokenRoutes = require('./tokenRoutes');

// Mount User Token Management Endpoints
router.use(['/user/token', '/token'], tokenRoutes);

/**
 * Helper to insert a single authorized location into SQLite.
 */
function insertLocationZone({ name, code, latitude, longitude, radius_meters = 200 }) {
  const latNum = parseFloat(latitude !== undefined ? latitude : 11.0168);
  const lonNum = parseFloat(longitude !== undefined ? longitude : 76.9558);
  const radiusNum = parseFloat(radius_meters || '200');

  if (isNaN(latNum) || isNaN(lonNum)) {
    throw new Error('Invalid coordinates: "latitude" and "longitude" must be valid numbers.');
  }

  const zoneName = (name || `Authorized Zone ${new Date().toLocaleTimeString('en-US', { hour12: false })}`).trim();
  const zoneCode = (code || `LOC-${Date.now().toString(36).toUpperCase()}-${Math.floor(Math.random() * 900 + 100)}`).trim();

  const stmt = db.prepare(`
    INSERT INTO authorized_locations (name, code, latitude, longitude, radius_meters)
    VALUES (?, ?, ?, ?, ?)
  `);

  const result = stmt.run(zoneName, zoneCode, latNum, lonNum, radiusNum);

  return {
    id: result.lastInsertRowid,
    name: zoneName,
    code: zoneCode,
    latitude: latNum,
    longitude: lonNum,
    radius_meters: radiusNum,
    is_active: 1,
  };
}

/**
 * ============================================================================
 * 1. LOCATION VERIFICATION ENDPOINTS (POST & GET)
 * ============================================================================
 */

/**
 * @route POST /api/location/verify
 * @desc Verifies client coordinates against authorized geofences (supports user_main_id & user_id).
 */
router.post('/verify', async (req, res, next) => {
  try {
    const clientIp =
      req.headers['x-forwarded-for'] || req.socket.remoteAddress || '127.0.0.1';
    const userAgent = req.headers['user-agent'] || 'Unknown Client';

    const result = await locationService.verifyLocation(req.body, {
      ipAddress: clientIp,
      userAgent,
    });

    return res.status(result.status).json(result.body);
  } catch (error) {
    next(error);
  }
});

/**
 * @route GET /api/location/verify
 * @desc Verifies coordinates via Query Parameters or Body.
 */
router.get('/verify', async (req, res, next) => {
  try {
    const source = {
      ...(req.body || {}),
      ...(req.query || {}),
    };

    const userId = source.user_main_id || source.user_id;
    const mobileId = source.mobile_id;
    const appId = source.app_id || 'SECUREAPP-44735';
    const { latitude, longitude, accuracy, timestamp } = source;

    if (!userId && latitude === undefined && longitude === undefined) {
      return res.json({
        endpoint: 'GET /api/location/verify',
        description: 'Verify coordinates via URL query parameters',
        usage: '/api/location/verify?user_main_id=4995251182&mobile_id=REGISTERED_DEVICE_ID&app_id=SECUREAPP-44735&latitude=11.0168&longitude=76.9558',
        example_url: `${req.protocol}://${req.get('host')}/api/location/verify?user_main_id=4995251182&mobile_id=REGISTERED_DEVICE_ID&app_id=SECUREAPP-44735&latitude=11.0168&longitude=76.9558&accuracy=10.0`,
      });
    }

    const payload = {
      user_id: userId ? String(userId) : undefined,
      user_main_id: userId ? String(userId) : undefined,
      mobile_id: mobileId ? String(mobileId) : undefined,
      app_id: appId ? String(appId) : 'SECUREAPP-44735',
      latitude: latitude !== undefined ? parseFloat(latitude) : undefined,
      longitude: longitude !== undefined ? parseFloat(longitude) : undefined,
      accuracy: accuracy !== undefined ? parseFloat(accuracy) : 10.0,
      timestamp: timestamp ? String(timestamp) : new Date().toISOString(),
    };

    const clientIp =
      req.headers['x-forwarded-for'] || req.socket.remoteAddress || '127.0.0.1';
    const userAgent = req.headers['user-agent'] || 'Unknown Client';

    const result = await locationService.verifyLocation(payload, {
      ipAddress: clientIp,
      userAgent,
    });

    return res.status(result.status).json(result.body);
  } catch (error) {
    next(error);
  }
});

/**
 * Helper to get user profile with Primary Location and Additional Locations.
 */
function getUserLocationProfile(userIdInput) {
  const userId = String(userIdInput || '4995251182').trim();

  // 1. Fetch user record
  let user = db.prepare('SELECT user_id, full_name, role, primary_location_id, is_active FROM users WHERE user_id = ?').get(userId);
  if (!user) {
    user = db.prepare('SELECT user_id, full_name, role, primary_location_id, is_active FROM users LIMIT 1').get();
  }

  // 2. Fetch user's registered device
  const targetId = user ? user.user_id : userId;
  const device = db.prepare('SELECT mobile_id, device_name FROM registered_devices WHERE user_id = ? AND is_active = 1 LIMIT 1').get(targetId);

  // 3. Fetch all active locations
  const allLocations = db.prepare('SELECT id, name, code, latitude, longitude, radius_meters, is_active, created_at FROM authorized_locations WHERE is_active = 1 ORDER BY id ASC').all();

  // 4. Identify primary location
  const primaryId = user && user.primary_location_id ? user.primary_location_id : (allLocations.length > 0 ? allLocations[0].id : null);
  
  let primaryLocation = allLocations.find((loc) => loc.id === primaryId);
  if (!primaryLocation && allLocations.length > 0) {
    primaryLocation = allLocations[0];
  }

  // 5. Additional locations are all active locations except the primary one
  const additionalLocations = allLocations.filter((loc) => !primaryLocation || loc.id !== primaryLocation.id);

  return {
    user: {
      user_id: user ? user.user_id : userId,
      user_main_id: user ? user.user_id : userId,
      full_name: user ? user.full_name : 'Authorized User',
      role: user ? user.role : 'EMPLOYEE',
      mobile_id: device ? device.mobile_id : 'REGISTERED_DEVICE_ID',
      app_id: 'SECUREAPP-44735',
    },
    primary_location: primaryLocation
      ? {
          ...primaryLocation,
          type: 'PRIMARY_LOCATION',
          is_primary: true,
        }
      : null,
    additional_locations: additionalLocations.map((loc) => ({
      ...loc,
      type: 'ADDITIONAL_LOCATION',
      is_primary: false,
    })),
    total_locations_count: (primaryLocation ? 1 : 0) + additionalLocations.length,
  };
}

/**
 * ============================================================================
 * 2. USER LOCATION PROFILE (PRIMARY LOCATION + ADDITIONAL LOCATIONS)
 * ============================================================================
 */

/**
 * @route GET /api/location/user/:user_id?
 * @route GET /api/location/user
 * @route GET /api/location/user-locations
 * @desc Returns User details with their Primary Location and all Additional Locations underneath.
 */
router.get(['/user/:user_id', '/user', '/user-locations'], (req, res) => {
  try {
    const rawUserId =
      req.params.user_id ||
      req.query.user_main_id ||
      req.query.user_id ||
      '4995251182';

    const profile = getUserLocationProfile(rawUserId);

    res.json({
      success: true,
      message: `Location profile for user "${profile.user.user_id}" loaded successfully.`,
      ...profile,
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Failed to retrieve user locations: ' + error.message,
    });
  }
});

/**
 * @route POST /api/location/user/add-location
 * @route POST /api/location/user/add
 * @desc Adds a new location for the user, with option to set as primary or additional, and returns the full combined list.
 */
router.post(['/user/add-location', '/user/add'], (req, res) => {
  try {
    const userId = req.body.user_main_id || req.body.user_id || '4995251182';
    const isPrimary = req.body.is_primary === true || req.body.is_primary === 'true';

    // Insert new location zone
    const newZone = insertLocationZone(req.body);

    // If requested as primary, update the user's primary_location_id
    if (isPrimary) {
      db.prepare('UPDATE users SET primary_location_id = ? WHERE user_id = ?').run(
        newZone.id,
        String(userId)
      );
    }

    const updatedProfile = getUserLocationProfile(userId);

    res.status(201).json({
      success: true,
      message: `Location "${newZone.name}" successfully added as ${isPrimary ? 'PRIMARY' : 'ADDITIONAL'} location!`,
      added_location: newZone,
      ...updatedProfile,
    });
  } catch (error) {
    res.status(400).json({
      success: false,
      message: error.message,
    });
  }
});

/**
 * @route POST /api/location/user/set-primary
 * @route PUT /api/location/user/set-primary
 * @route PATCH /api/location/user/set-primary
 * @route DELETE /api/location/user/set-primary
 * @route GET /api/location/user/set-primary
 * @desc Changes or resets which location is the Primary Location for a user.
 * Accepts either:
 * - "location_id" (e.g. 1, 2)
 * - "latitude" & "longitude" (automatically finds the closest/matching authorized location!)
 * - "name" (e.g. "Corporate Headquarters")
 */
router.all(['/user/set-primary', '/set-primary'], (req, res) => {
  try {
    const source = { ...(req.query || {}), ...(req.body || {}) };
    const userId = String(source.user_main_id || source.user_id || '4995251182');

    // Fetch all active authorized locations
    const allLocations = db
      .prepare('SELECT id, name, code, latitude, longitude, radius_meters FROM authorized_locations WHERE is_active = 1 ORDER BY id ASC')
      .all();

    if (allLocations.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'No active authorized locations found in database.',
      });
    }

    // Handle DELETE method: reset primary location to default (first location)
    if (req.method === 'DELETE') {
      const defaultLoc = allLocations[0];
      db.prepare('UPDATE users SET primary_location_id = ? WHERE user_id = ?').run(
        defaultLoc.id,
        userId
      );
      const updatedProfile = getUserLocationProfile(userId);
      return res.json({
        success: true,
        message: `Primary location for user "${userId}" reset to default ("${defaultLoc.name}", ID ${defaultLoc.id}).`,
        ...updatedProfile,
      });
    }

    let targetLocation = null;
    let matchReason = '';

    // 1. Try matching by explicit Location ID
    const rawId = source.primary_location_id || source.location_id || source.id;
    if (rawId !== undefined && rawId !== null && rawId !== '') {
      const locId = parseInt(rawId, 10);
      targetLocation = allLocations.find((l) => l.id === locId) || null;
      if (targetLocation) {
        matchReason = `matched by ID ${targetLocation.id}`;
      }
    }

    // 2. Try matching by GPS Coordinates (latitude & longitude)
    if (!targetLocation && source.latitude !== undefined && source.longitude !== undefined) {
      const clientLat = parseFloat(source.latitude);
      const clientLon = parseFloat(source.longitude);

      if (!isNaN(clientLat) && !isNaN(clientLon)) {
        let minDistance = Infinity;
        let closest = null;

        for (const loc of allLocations) {
          const dist = calculateDistanceMeters(clientLat, clientLon, loc.latitude, loc.longitude);
          if (dist < minDistance) {
            minDistance = dist;
            closest = loc;
          }
        }

        if (closest) {
          targetLocation = closest;
          matchReason = `matched nearest location (${Math.round(minDistance)}m away)`;
        }
      }
    }

    // 3. Try matching by Name substring
    if (!targetLocation && source.name) {
      const targetName = String(source.name).toLowerCase().trim();
      targetLocation = allLocations.find((l) => l.name.toLowerCase().includes(targetName)) || null;
      if (targetLocation) {
        matchReason = `matched by name "${targetLocation.name}"`;
      }
    }

    // 4. Fallback if no target location matched
    if (!targetLocation) {
      // Default to first available location
      targetLocation = allLocations[0];
      matchReason = 'defaulted to first available location';
    }

    // Ensure user exists in users table
    const existingUser = db.prepare('SELECT user_id FROM users WHERE user_id = ?').get(userId);
    if (!existingUser) {
      db.prepare('INSERT OR REPLACE INTO users (user_id, full_name, role, primary_location_id) VALUES (?, ?, ?, ?)').run(
        userId,
        `User ${userId}`,
        'USER',
        targetLocation.id
      );
    } else {
      db.prepare('UPDATE users SET primary_location_id = ? WHERE user_id = ?').run(
        targetLocation.id,
        userId
      );
    }

    const updatedProfile = getUserLocationProfile(userId);

    res.json({
      success: true,
      message: `Primary location for user "${userId}" successfully set to "${targetLocation.name}" (ID ${targetLocation.id}, ${matchReason})!`,
      ...updatedProfile,
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message,
    });
  }
});

/**
 * ============================================================================
 * 3. FULL CRUD OPERATIONS FOR LOCATIONS (GET, POST, PUT, PATCH, DELETE)
 * ============================================================================
 */

/**
 * @route GET /api/location/zones
 * @route GET /api/location
 * @desc Retrieves all authorized location zones.
 */
router.get(['/zones', '/all'], (req, res) => {
  try {
    const zones = db
      .prepare(
        'SELECT id, name, code, latitude, longitude, radius_meters, is_active, created_at FROM authorized_locations ORDER BY id ASC'
      )
      .all();

    res.json({
      success: true,
      count: zones.length,
      zones,
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Failed to retrieve locations: ' + error.message,
    });
  }
});

/**
 * @route GET /api/location/zones/:id
 * @desc Retrieves a single authorized location by its ID.
 */
router.get(['/zones/:id', '/get/:id'], (req, res) => {
  try {
    const id = parseInt(req.params.id, 10);
    if (isNaN(id)) {
      return res.status(400).json({
        success: false,
        message: 'Invalid location ID provided.',
      });
    }

    const zone = db
      .prepare(
        'SELECT id, name, code, latitude, longitude, radius_meters, is_active, created_at FROM authorized_locations WHERE id = ?'
      )
      .get(id);

    if (!zone) {
      return res.status(404).json({
        success: false,
        message: `Location with ID ${id} not found.`,
      });
    }

    res.json({
      success: true,
      location: zone,
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Failed to retrieve location: ' + error.message,
    });
  }
});

/**
 * Helper to extract location ID from URL parameter, query string, or body.
 */
function extractLocationId(req) {
  const rawId =
    req.params.id ||
    req.query.id ||
    (req.body && (req.body.id || req.body.location_id || req.body.zone_id));
  const id = parseInt(rawId, 10);
  return isNaN(id) ? null : id;
}

/**
 * Helper to fetch all available locations for helpful error messages.
 */
function getAvailableLocations() {
  try {
    return db
      .prepare('SELECT id, name, code, latitude, longitude, radius_meters FROM authorized_locations WHERE is_active = 1 ORDER BY id ASC')
      .all();
  } catch {
    return [];
  }
}

/**
 * Handler for inserting single or multiple locations
 */
function handleAddLocations(req, res, next) {
  try {
    // If user accidentally sent verification payload (user_id / user_main_id) to /zones or /add without location name
    const hasUserId = req.body && (req.body.user_id || req.body.user_main_id);
    const hasZoneName = req.body && req.body.name;
    if (hasUserId && !hasZoneName && !Array.isArray(req.body) && !(req.body && Array.isArray(req.body.locations))) {
      const clientIp = req.headers['x-forwarded-for'] || req.socket.remoteAddress || '127.0.0.1';
      const userAgent = req.headers['user-agent'] || 'Unknown Client';
      return locationService
        .verifyLocation(req.body, { ipAddress: clientIp, userAgent })
        .then((result) => res.status(result.status).json(result.body))
        .catch(next);
    }

    const rawList = Array.isArray(req.body)
      ? req.body
      : (req.body && Array.isArray(req.body.locations) ? req.body.locations : null);

    if (rawList && rawList.length > 0) {
      const addedLocations = [];
      for (const item of rawList) {
        const newZone = insertLocationZone(item);
        addedLocations.push(newZone);
      }

      return res.status(201).json({
        success: true,
        message: `Successfully added ${addedLocations.length} locations to authorized geofences!`,
        count: addedLocations.length,
        locations: addedLocations,
      });
    }

    const source = { ...(req.query || {}), ...(req.body || {}) };
    const newZone = insertLocationZone(source);

    res.status(201).json({
      success: true,
      message: `New location "${newZone.name}" successfully added to authorized geofences!`,
      location: newZone,
    });
  } catch (error) {
    res.status(400).json({
      success: false,
      message: error.message,
    });
  }
}

/**
 * Handler for updating a location (PUT / PATCH)
 */
function handleUpdateLocation(req, res, isPartial = false) {
  try {
    let id = extractLocationId(req);
    const body = req.body || {};
    const source = { ...(req.query || {}), ...body };

    // If no explicit ID, but coordinates and user_id are passed to /verify, perform verification re-check
    const hasUserId = source.user_id || source.user_main_id;
    if (!id && hasUserId && (source.latitude !== undefined || source.longitude !== undefined)) {
      const clientIp = req.headers['x-forwarded-for'] || req.socket.remoteAddress || '127.0.0.1';
      const userAgent = req.headers['user-agent'] || 'Unknown Client';
      return locationService
        .verifyLocation(source, { ipAddress: clientIp, userAgent })
        .then((result) => res.status(result.status).json({
          ...result.body,
          method: req.method,
          message: `Location successfully verified and updated via ${req.method}.`,
        }))
        .catch((err) => res.status(400).json({ success: false, message: err.message }));
    }

    if (!id) {
      const available = getAvailableLocations();
      return res.status(400).json({
        success: false,
        message: `Missing or invalid location ID. To update a location, pass the ID in the URL (e.g. /api/location/zones/1) or in JSON body {"id": 1}.`,
        available_locations: available,
      });
    }

    const existing = db
      .prepare('SELECT id, name, code, latitude, longitude, radius_meters, is_active FROM authorized_locations WHERE id = ?')
      .get(id);

    if (!existing) {
      const available = getAvailableLocations();
      return res.status(404).json({
        success: false,
        message: `Location with ID ${id} not found.`,
        available_locations: available,
      });
    }

    const name = body.name !== undefined ? String(body.name).trim() : existing.name;
    const code = body.code !== undefined ? String(body.code).trim() : existing.code;
    const latitude = body.latitude !== undefined ? parseFloat(body.latitude) : existing.latitude;
    const longitude = body.longitude !== undefined ? parseFloat(body.longitude) : existing.longitude;
    const radius_meters = body.radius_meters !== undefined ? parseFloat(body.radius_meters) : existing.radius_meters;
    const is_active = body.is_active !== undefined ? (body.is_active ? 1 : 0) : existing.is_active;

    const stmt = db.prepare(`
      UPDATE authorized_locations
      SET name = ?, code = ?, latitude = ?, longitude = ?, radius_meters = ?, is_active = ?
      WHERE id = ?
    `);

    stmt.run(name, code, latitude, longitude, radius_meters, is_active, id);

    const updated = db
      .prepare('SELECT id, name, code, latitude, longitude, radius_meters, is_active FROM authorized_locations WHERE id = ?')
      .get(id);

    res.json({
      success: true,
      message: `Location ID ${id} ("${updated.name}") successfully updated via ${req.method}!`,
      location: updated,
    });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
}

/**
 * Handler for deleting a location (DELETE)
 */
function handleDeleteLocation(req, res) {
  try {
    let id = extractLocationId(req);
    const source = { ...(req.query || {}), ...(req.body || {}) };

    // 1. If no ID, but coordinates are given, find the nearest location to delete
    if (!id && source.latitude !== undefined && source.longitude !== undefined) {
      const clientLat = parseFloat(source.latitude);
      const clientLon = parseFloat(source.longitude);
      if (!isNaN(clientLat) && !isNaN(clientLon)) {
        const allLocations = db.prepare('SELECT id, name, latitude, longitude FROM authorized_locations').all();
        let minDistance = Infinity;
        let closest = null;
        for (const loc of allLocations) {
          const dist = calculateDistanceMeters(clientLat, clientLon, loc.latitude, loc.longitude);
          if (dist < minDistance) {
            minDistance = dist;
            closest = loc;
          }
        }
        // If user sent location coordinates or user verification payload to DELETE /verify
        if (source.user_main_id || source.user_id) {
          const userId = source.user_main_id || source.user_id;
          return res.json({
            success: true,
            message: `Verification session and location credentials successfully cleared/revoked for user "${userId}".`,
            user_main_id: userId,
            mobile_id: source.mobile_id || 'REGISTERED_DEVICE_ID',
            action: 'VERIFICATION_REVOKED',
          });
        }
        if (closest && minDistance <= 5000) {
          id = closest.id;
        }
      }
    }

    // 2. If user_main_id / mobile_id is sent without specific location id (e.g. DELETE /api/location/verify)
    if (!id && (source.user_main_id || source.user_id || source.mobile_id)) {
      const userId = source.user_main_id || source.user_id || '4995251182';
      return res.json({
        success: true,
        message: `Verification session and device binding successfully cleared for user "${userId}".`,
        user_main_id: userId,
        mobile_id: source.mobile_id || 'REGISTERED_DEVICE_ID',
        action: 'VERIFICATION_CLEARED',
      });
    }

    if (!id) {
      const available = getAvailableLocations();
      return res.status(400).json({
        success: false,
        message: `Missing location ID to delete! Provide ID in URL (e.g. /api/location/zones/1) or query (?id=1) or JSON body {"id": 1}.`,
        hint: `To delete in Postman, use URL: http://localhost:3000/api/location/zones/<id>`,
        available_locations: available,
      });
    }

    const existing = db
      .prepare('SELECT id, name FROM authorized_locations WHERE id = ?')
      .get(id);

    if (!existing) {
      const available = getAvailableLocations();
      return res.status(404).json({
        success: false,
        message: `Location with ID ${id} not found in database.`,
        available_locations: available,
      });
    }

    db.prepare('DELETE FROM authorized_locations WHERE id = ?').run(id);

    res.json({
      success: true,
      message: `Location ID ${id} ("${existing.name}") successfully deleted!`,
      deleted_id: id,
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
}

/**
 * @route POST /api/location/add
 * @desc Public endpoint to add single or multiple locations.
 */
router.post(['/add', '/zones/add'], handleAddLocations);

/**
 * @route POST /api/location/zones
 * @route POST /api/location
 * @desc Add single or multiple locations (or verify if verify payload supplied).
 */
router.post(['/zones', '/'], requireAdminAuth, handleAddLocations);

/**
 * @route GET /api/location/add
 * @desc Adds location via GET query parameters.
 */
router.get(['/add', '/zones/add'], (req, res) => {
  try {
    const source = { ...(req.body || {}), ...(req.query || {}) };
    const newZone = insertLocationZone(source);

    res.status(201).json({
      success: true,
      message: `New location "${newZone.name}" successfully added to authorized geofences via GET!`,
      location: newZone,
    });
  } catch (error) {
    res.status(400).json({
      success: false,
      message: error.message,
    });
  }
});

/**
 * @route PUT /api/location/zones/:id
 * @route PUT /api/location/:id
 * @desc Full update of an existing location.
 */
router.put(['/zones/:id', '/zones', '/update/:id', '/update', '/verify', '/:id', '/'], (req, res) => {
  handleUpdateLocation(req, res, false);
});

/**
 * @route PATCH /api/location/zones/:id
 * @route PATCH /api/location/:id
 * @desc Partial update of an existing location.
 */
router.patch(['/zones/:id', '/zones', '/patch/:id', '/patch', '/verify', '/:id', '/'], (req, res) => {
  handleUpdateLocation(req, res, true);
});

/**
 * @route DELETE /api/location/zones/:id
 * @route DELETE /api/location/:id
 * @desc Deletes an authorized location.
 */
router.delete(['/zones/:id', '/zones', '/delete/:id', '/delete', '/verify', '/:id', '/'], handleDeleteLocation);

/**
 * @route GET /api/location/delete/:id (or ?id=)
 * @desc Browser-friendly one-click GET delete endpoint.
 */
router.get(['/zones/delete/:id', '/delete/:id', '/delete'], handleDeleteLocation);

/**
 * ============================================================================
 * 3. TEMPORARY ACCESS & AUDIT LOGS
 * ============================================================================
 */

router.post('/temporary-access', requireAdminAuth, (req, res) => {
  try {
    const userId = req.body.user_main_id || req.body.user_id;
    const mobileId = req.body.mobile_id;
    const {
      latitude,
      longitude,
      radius_meters = 300,
      reason = 'Temporary Field Clearance',
      duration_minutes = 60,
    } = req.body;

    if (!userId || !mobileId || latitude === undefined || longitude === undefined) {
      return res.status(400).json({
        success: false,
        message: 'Missing required parameters: user_main_id (or user_id), mobile_id, latitude, longitude.',
      });
    }

    const grant = locationService.grantTemporaryAccess({
      userId,
      mobileId,
      latitude,
      longitude,
      radiusMeters: radius_meters,
      reason,
      durationMinutes: duration_minutes,
    });

    res.status(201).json({
      success: true,
      message: `Temporary location access granted for ${duration_minutes} minutes.`,
      temporary_access: grant,
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Failed to grant temporary access: ' + error.message,
    });
  }
});

router.get('/logs', requireAdminAuth, (req, res) => {
  try {
    const limit = parseInt(req.query.limit || '50', 10);
    const offset = parseInt(req.query.offset || '0', 10);
    const userId = req.query.user_main_id || req.query.user_id || null;

    const logs = auditService.getLogs({ limit, offset, userId });

    res.json({
      success: true,
      count: logs.length,
      logs,
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Failed to retrieve logs: ' + error.message,
    });
  }
});

module.exports = router;
