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
      primary_location_id INTEGER DEFAULT 1,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP)
    );
  `);

  // Ensure primary_location_id column exists if table was previously created
  try {
    db.exec(`ALTER TABLE users ADD COLUMN primary_location_id INTEGER DEFAULT 1;`);
  } catch (err) {
    // Column already exists, safe to ignore
  }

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

  // ==========================================================================
  // AUTOMATED TOKEN & WEBHOOK SYSTEM TABLES (Requirements 1 - 10)
  // ==========================================================================

  // TABLE 1: user_tokens
  db.exec(`
    CREATE TABLE IF NOT EXISTS user_tokens (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id TEXT NOT NULL,
      app_id TEXT NOT NULL,
      application_name TEXT,
      user_token TEXT UNIQUE,
      token TEXT UNIQUE,
      user_main_id TEXT,
      mobile_id TEXT,
      token_type TEXT NOT NULL DEFAULT 'Bearer',
      role TEXT NOT NULL DEFAULT 'USER',
      latitude REAL,
      longitude REAL,
      is_active INTEGER NOT NULL DEFAULT 1,
      login_count INTEGER NOT NULL DEFAULT 1,
      expires_at TEXT NOT NULL,
      login_time TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP),
      sync_status TEXT NOT NULL DEFAULT 'Pending',
      created_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP),
      updated_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP)
    );
  `);

  // Migrate any missing columns in user_tokens if table previously existed
  const userTokenCols = [
    { name: 'application_name', type: 'TEXT' },
    { name: 'user_token', type: 'TEXT' },
    { name: 'login_count', type: 'INTEGER DEFAULT 1' },
    { name: 'login_time', type: 'TEXT' },
    { name: 'sync_status', type: "TEXT DEFAULT 'Pending'" },
    { name: 'updated_at', type: 'TEXT' },
  ];
  for (const col of userTokenCols) {
    try {
      db.exec(`ALTER TABLE user_tokens ADD COLUMN ${col.name} ${col.type};`);
    } catch (e) {
      // Column already exists
    }
  }

  // TABLE 2: manual_user_tokens (Application Token & Webhook Configuration)
  db.exec(`
    CREATE TABLE IF NOT EXISTS manual_user_tokens (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      app_id TEXT UNIQUE NOT NULL,
      application_name TEXT NOT NULL,
      api_endpoint TEXT NOT NULL,
      http_method TEXT NOT NULL DEFAULT 'POST',
      lifetime INTEGER NOT NULL DEFAULT 5,
      lifetime_unit TEXT NOT NULL DEFAULT 'Minutes',
      auto_regenerate INTEGER NOT NULL DEFAULT 1,
      status TEXT NOT NULL DEFAULT 'Active',
      created_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP),
      updated_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP)
    );
  `);

  // TABLE 3: user_login_received (Inbound Mobile Login Audit)
  db.exec(`
    CREATE TABLE IF NOT EXISTS user_login_received (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      userid TEXT NOT NULL,
      app_id TEXT NOT NULL,
      username_or_email TEXT,
      ime_number TEXT,
      latitude REAL,
      longitude REAL,
      login_count INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP)
    );
  `);

  // TABLE 4: token_delivery_audit (Webhook Delivery Audit Log)
  db.exec(`
    CREATE TABLE IF NOT EXISTS token_delivery_audit (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id TEXT NOT NULL,
      app_id TEXT NOT NULL,
      user_token_reference TEXT NOT NULL,
      endpoint_url TEXT NOT NULL,
      request_payload TEXT NOT NULL,
      response_status INTEGER,
      response_body TEXT,
      delivery_status TEXT NOT NULL,
      retry_count INTEGER NOT NULL DEFAULT 0,
      sent_time TEXT,
      created_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP)
    );
  `);

  // TABLE 5: sync_queue (Background Retry Delivery Queue)
  db.exec(`
    CREATE TABLE IF NOT EXISTS sync_queue (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id TEXT NOT NULL,
      app_id TEXT NOT NULL,
      token_record_id INTEGER NOT NULL,
      target_endpoint TEXT NOT NULL,
      retry_count INTEGER NOT NULL DEFAULT 0,
      max_retries INTEGER NOT NULL DEFAULT 3,
      status TEXT NOT NULL DEFAULT 'Pending',
      next_retry_at TEXT NOT NULL,
      last_error TEXT,
      created_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP),
      updated_at TEXT NOT NULL DEFAULT (CURRENT_TIMESTAMP),
      FOREIGN KEY (token_record_id) REFERENCES user_tokens(id)
    );
  `);

  // Create Indexes for high performance querying
  db.exec(`
    CREATE INDEX IF NOT EXISTS idx_user_tokens_lookup ON user_tokens(user_id, app_id);
    CREATE INDEX IF NOT EXISTS idx_user_tokens_status ON user_tokens(sync_status);
    CREATE INDEX IF NOT EXISTS idx_login_received_user ON user_login_received(userid, app_id);
    CREATE INDEX IF NOT EXISTS idx_sync_queue_status ON sync_queue(status, next_retry_at);
    CREATE INDEX IF NOT EXISTS idx_delivery_audit_user ON token_delivery_audit(user_id, app_id);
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

  // Always ensure user 4995251182 exists
  const checkUser4995 = db.prepare('SELECT user_id FROM users WHERE user_id = ?').get('4995251182');
  if (!checkUser4995) {
    db.prepare('INSERT OR REPLACE INTO users (user_id, full_name, role) VALUES (?, ?, ?)')
      .run('4995251182', 'Production User (4995251182)', 'USER');
    db.prepare('INSERT OR IGNORE INTO registered_devices (user_id, mobile_id, device_name) VALUES (?, ?, ?)')
      .run('4995251182', 'REGISTERED_DEVICE_ID', 'Primary Registered Device');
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

  // Seed default application configurations in manual_user_tokens
  const checkAppConfigs = db.prepare('SELECT COUNT(*) as count FROM manual_user_tokens').get();
  if (checkAppConfigs.count === 0) {
    const insertAppConfig = db.prepare(`
      INSERT INTO manual_user_tokens (
        app_id, application_name, api_endpoint, http_method, lifetime, lifetime_unit, auto_regenerate, status
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    `);

    insertAppConfig.run(
      'SECUREAPP-44735',
      'Secure Mobile Banking App',
      'https://secureapp.circuitpointcare.com/api/v1/user-tokens/receive',
      'POST',
      24,
      'Hours',
      1,
      'Active'
    );

    insertAppConfig.run(
      'APP-FIN-01',
      'Field Sales App',
      'https://secureapp.circuitpointcare.com/api/v1/user-tokens/receive',
      'POST',
      5,
      'Minutes',
      1,
      'Active'
    );
  }

  // Synchronize base login count and placeholder tokens for primary user 4282284422
  try {
    db.prepare(`
      UPDATE user_tokens 
      SET login_count = 35 
      WHERE (user_id = '4282284422' OR user_main_id = '4282284422') AND login_count < 35
    `).run();
  } catch (e) {}
}

initDatabase();

module.exports = db;
module.exports.pingDatabase = pingDatabase;
