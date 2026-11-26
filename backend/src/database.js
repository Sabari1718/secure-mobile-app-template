const fs = require('node:fs');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');
const config = require('./config');

// Ensure parent data directory exists (e.g. Render persistent disk /var/data)
const dataDir = path.dirname(config.databasePath);
if (!fs.existsSync(dataDir)) {
  fs.mkdirSync(dataDir, { recursive: true });
  console.log(`[Database]: Created database directory at "${dataDir}"`);
}

console.log(`[Database]: Initializing SQLite database at "${config.databasePath}"`);

let db;
try {
  db = new DatabaseSync(config.databasePath);
} catch (err) {
  console.error(`[Database Error]: Failed to open SQLite database at "${config.databasePath}":`, err);
  throw err;
}

/**
 * Verifies database liveness for health check probes.
 */
function pingDatabase() {
  try {
    const result = db.prepare('SELECT 1 as healthy').get();
    return result && result.healthy === 1;
  } catch (err) {
    return false;
  }
}

/**
 * Initializes tables and initial seed data if not present.
 */
function initDatabase() {
  // 1. Authorized Locations Table
  db.exec(`
    CREATE TABLE IF NOT EXISTS authorized_locations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      code TEXT UNIQUE NOT NULL,
      latitude REAL NOT NULL,
      longitude REAL NOT NULL,
      radius_meters REAL NOT NULL DEFAULT 200,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP)
    );
  `);

  // 2. Users Table
  db.exec(`
    CREATE TABLE IF NOT EXISTS users (
      user_id TEXT PRIMARY KEY,
      full_name TEXT NOT NULL,
      role TEXT NOT NULL DEFAULT 'EMPLOYEE',
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP)
    );
  `);

  // 3. Registered Devices (Hardware binding)
  db.exec(`
    CREATE TABLE IF NOT EXISTS registered_devices (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id TEXT NOT NULL,
      mobile_id TEXT NOT NULL,
      device_name TEXT,
      is_active INTEGER NOT NULL DEFAULT 1,
      registered_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP),
      FOREIGN KEY (user_id) REFERENCES users(user_id),
      UNIQUE(user_id, mobile_id)
    );
  `);

  // 4. Temporary Location Access (with 60-minute expiry)
  db.exec(`
    CREATE TABLE IF NOT EXISTS temporary_access (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id TEXT NOT NULL,
      mobile_id TEXT NOT NULL,
      latitude REAL NOT NULL,
      longitude REAL NOT NULL,
      radius_meters REAL NOT NULL DEFAULT 300,
      reason TEXT NOT NULL,
      granted_at TEXT NOT NULL,
      expires_at TEXT NOT NULL,
      is_revoked INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP)
    );
  `);

  // 5. Location Verification Audit Logs
  db.exec(`
    CREATE TABLE IF NOT EXISTS verification_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id TEXT NOT NULL,
      mobile_id TEXT NOT NULL,
      app_id TEXT NOT NULL,
      latitude REAL NOT NULL,
      longitude REAL NOT NULL,
      accuracy REAL,
      client_timestamp TEXT,
      server_timestamp TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP),
      access_granted INTEGER NOT NULL,
      location_verified INTEGER NOT NULL,
      matched_location_name TEXT,
      calculated_distance_meters REAL,
      access_type TEXT,
      failure_reason TEXT,
      ip_address TEXT,
      user_agent TEXT
    );
  `);

  seedInitialData();
}

/**
 * Seeds initial corporate zones, users, and registered devices for out-of-the-box operation.
 */
function seedInitialData() {
  // Seed Users
  const checkUsers = db.prepare('SELECT COUNT(*) as count FROM users').get();
  if (checkUsers.count === 0) {
    const insertUser = db.prepare(
      'INSERT INTO users (user_id, full_name, role) VALUES (?, ?, ?)'
    );
    insertUser.run('USER001', 'Default Developer User', 'DEVELOPER');
    insertUser.run('USR-SEC-88219', 'Senior Security Analyst', 'ANALYST');
    insertUser.run('USR-EXEC-1004', 'Executive Officer', 'EXECUTIVE');
  }

  // Seed Registered Devices
  const checkDevices = db
    .prepare('SELECT COUNT(*) as count FROM registered_devices')
    .get();
  if (checkDevices.count === 0) {
    const insertDevice = db.prepare(
      'INSERT INTO registered_devices (user_id, mobile_id, device_name) VALUES (?, ?, ?)'
    );
    insertDevice.run(
      'USER001',
      'REGISTERED_DEVICE_ID',
      'Primary Registered Test Device'
    );
    insertDevice.run(
      'USR-SEC-88219',
      'DEV-HW-SEC-0924X',
      'Corporate Encrypted Android Workphone'
    );
    insertDevice.run(
      'USR-EXEC-1004',
      'DEV-IOS-VIP-99',
      'Executive iPad Air'
    );
  }

  // Seed Authorized Locations
  const checkLocations = db
    .prepare('SELECT COUNT(*) as count FROM authorized_locations')
    .get();
  if (checkLocations.count === 0) {
    const insertLocation = db.prepare(`
      INSERT INTO authorized_locations (name, code, latitude, longitude, radius_meters)
      VALUES (?, ?, ?, ?, ?)
    `);

    insertLocation.run(
      'Corporate Headquarters (Primary Zone)',
      'HQ-MAIN',
      11.0168,
      76.9558,
      250.0 // 250 meters radius
    );

    insertLocation.run(
      'Downtown Financial Services Hub',
      'FIN-HUB-01',
      11.0200,
      76.9600,
      150.0 // 150 meters radius
    );

    insertLocation.run(
      'Regional Secure Disaster Recovery Center',
      'DR-ZONE-04',
      12.9716,
      77.5946,
      500.0 // 500 meters radius
    );
  }
}

initDatabase();

module.exports = db;
module.exports.pingDatabase = pingDatabase;
