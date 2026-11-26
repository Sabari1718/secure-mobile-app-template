const express = require('express');
const router = express.Router();
const db = require('../database');
const locationService = require('../services/locationService');
const auditService = require('../services/auditService');
const { requireAdminAuth } = require('../middleware/authMiddleware');

/**
 * @route POST /api/location/verify
 * @desc Verifies client coordinates against authorized geofences and device binding.
 * @access Client Public / Authenticated Mobile & Web App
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
 * @route GET /api/location/zones
 * @desc Retrieves all active authorized location zones.
 * @access Public / Client
 */
router.get('/zones', (req, res) => {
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
      message: 'Failed to retrieve authorized locations: ' + error.message,
    });
  }
});

/**
 * @route POST /api/location/zones
 * @desc Adds a new authorized geofence location.
 * @access Admin Protected (Requires X-Admin-Api-Key)
 */
router.post('/zones', requireAdminAuth, (req, res) => {
  try {
    const { name, code, latitude, longitude, radius_meters = 200 } = req.body;

    if (!name || !code || latitude === undefined || longitude === undefined) {
      return res.status(400).json({
        success: false,
        message: 'Missing required parameters: name, code, latitude, longitude.',
      });
    }

    const stmt = db.prepare(`
      INSERT INTO authorized_locations (name, code, latitude, longitude, radius_meters)
      VALUES (?, ?, ?, ?, ?)
    `);

    const result = stmt.run(name, code, latitude, longitude, radius_meters);

    res.status(201).json({
      success: true,
      message: `Authorized zone "${name}" created successfully.`,
      zone_id: result.lastInsertRowid,
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Failed to create zone: ' + error.message,
    });
  }
});

/**
 * @route POST /api/location/temporary-access
 * @desc Grants a 60-minute temporary location pass for field operations.
 * @access Admin Protected (Requires X-Admin-Api-Key)
 */
router.post('/temporary-access', requireAdminAuth, (req, res) => {
  try {
    const {
      user_id,
      mobile_id,
      latitude,
      longitude,
      radius_meters = 300,
      reason = 'Temporary Field Clearance',
      duration_minutes = 60,
    } = req.body;

    if (!user_id || !mobile_id || latitude === undefined || longitude === undefined) {
      return res.status(400).json({
        success: false,
        message: 'Missing required parameters: user_id, mobile_id, latitude, longitude.',
      });
    }

    const grant = locationService.grantTemporaryAccess({
      userId: user_id,
      mobileId: mobile_id,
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

/**
 * @route GET /api/location/logs
 * @desc Retrieves verification audit log trail.
 * @access Admin Protected (Requires X-Admin-Api-Key)
 */
router.get('/logs', requireAdminAuth, (req, res) => {
  try {
    const limit = parseInt(req.query.limit || '50', 10);
    const offset = parseInt(req.query.offset || '0', 10);
    const userId = req.query.user_id || null;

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
