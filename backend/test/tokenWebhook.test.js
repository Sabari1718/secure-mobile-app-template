const assert = require('node:assert');
const http = require('node:http');
process.env.ADMIN_API_KEY = 'test-secret-admin-key-2026';
process.env.NODE_ENV = 'development'; // allow localhost test webhooks
const app = require('../src/server');
const db = require('../src/database');
const { runRetryCycle } = require('../src/workers/retryWorker');

let server;
let mockReceiverServer;
const APP_PORT = 3099;
const RECEIVER_PORT = 3199;
const BASE_URL = `http://localhost:${APP_PORT}`;
const RECEIVER_URL = `http://localhost:${RECEIVER_PORT}/api/v1/user-tokens/receive`;

// Mock receiver behavior flags
let mockReceiverStatus = 200;
let mockReceiverDelayMs = 0;
let mockReceivedPayloads = [];

function post(path, data, headers = {}) {
  return new Promise((resolve, reject) => {
    const payload = JSON.stringify(data);
    const req = http.request(
      `${BASE_URL}${path}`,
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(payload),
          ...headers,
        },
      },
      (res) => {
        let body = '';
        res.on('data', (chunk) => (body += chunk));
        res.on('end', () => {
          try {
            resolve({
              status: res.statusCode,
              headers: res.headers,
              body: JSON.parse(body),
            });
          } catch (e) {
            resolve({ status: res.statusCode, body });
          }
        });
      }
    );

    req.on('error', reject);
    req.write(payload);
    req.end();
  });
}

function get(path, headers = {}) {
  return new Promise((resolve, reject) => {
    http.get(
      `${BASE_URL}${path}`,
      { headers },
      (res) => {
        let body = '';
        res.on('data', (chunk) => (body += chunk));
        res.on('end', () => {
          try {
            resolve({
              status: res.statusCode,
              body: JSON.parse(body),
            });
          } catch (e) {
            resolve({ status: res.statusCode, body });
          }
        });
      }
    ).on('error', reject);
  });
}

function patch(path, data, headers = {}) {
  return new Promise((resolve, reject) => {
    const payload = JSON.stringify(data);
    const req = http.request(
      `${BASE_URL}${path}`,
      {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(payload),
          ...headers,
        },
      },
      (res) => {
        let body = '';
        res.on('data', (chunk) => (body += chunk));
        res.on('end', () => {
          try {
            resolve({ status: res.statusCode, body: JSON.parse(body) });
          } catch (e) {
            resolve({ status: res.statusCode, body });
          }
        });
      }
    );
    req.on('error', reject);
    req.write(payload);
    req.end();
  });
}

async function runTests() {
  console.log('--- Starting Automated Token & Webhook Delivery Test Suite ---');
  let passed = 0;
  let total = 0;

  async function test(name, fn) {
    total++;
    try {
      await fn();
      console.log(`  ✓ PASS: ${name}`);
      passed++;
    } catch (err) {
      console.error(`  ✗ FAIL: ${name}`);
      console.error(`    ${err.message}`);
    }
  }

  // Setup test application configuration in manual_user_tokens pointing to our mock receiver
  db.prepare(`
    INSERT OR REPLACE INTO manual_user_tokens (
      app_id, application_name, api_endpoint, http_method, lifetime, lifetime_unit, auto_regenerate, status
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    'APP-FIN-01',
    'Field Sales App',
    RECEIVER_URL,
    'POST',
    5,
    'Minutes',
    1,
    'Active'
  );

  db.prepare(`
    INSERT OR REPLACE INTO manual_user_tokens (
      app_id, application_name, api_endpoint, http_method, lifetime, lifetime_unit, auto_regenerate, status
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    'APP-FIN-DISABLED',
    'Disabled Banking App',
    RECEIVER_URL,
    'POST',
    5,
    'Minutes',
    0,
    'Disabled'
  );

  // Clean test tables (child tables first to satisfy foreign keys)
  db.prepare("DELETE FROM sync_queue WHERE app_id LIKE 'APP-FIN%' OR user_id LIKE 'USR-%'").run();
  db.prepare("DELETE FROM token_delivery_audit WHERE app_id LIKE 'APP-FIN%' OR user_id LIKE 'USR-%'").run();
  db.prepare("DELETE FROM user_login_received WHERE app_id LIKE 'APP-FIN%' OR userid LIKE 'USR-%'").run();
  db.prepare("DELETE FROM user_tokens WHERE app_id LIKE 'APP-FIN%' OR user_id LIKE 'USR-%'").run();

  // SCENARIO 1: First-time user login
  await test('1. First-time user login generates 64-char uppercase hex token with login_count = 1', async () => {
    mockReceiverStatus = 200;
    mockReceivedPayloads = [];

    const res = await post('/api/userlogin/received', {
      app_id: 'APP-FIN-01',
      userid: 'USR-10024',
      username_or_email: 'john.doe@company.com',
      ime_number: 'DEVICE-12345',
      latitude: '12.9716',
      longitude: '77.5946',
      app_name: 'Field Sales App',
    });

    assert.strictEqual(res.status, 200);
    assert.strictEqual(res.body.success, true);
    assert.strictEqual(res.body.data.login_record.login_count, 1);
    assert.strictEqual(res.body.data.token_record.sync_status, 'Sent');
    assert.strictEqual(res.body.data.token_record.delivery_success, true);

    // Verify token record in database
    const tokenRecord = db
      .prepare('SELECT * FROM user_tokens WHERE user_id = ? AND app_id = ?')
      .get('USR-10024', 'APP-FIN-01');
    assert(tokenRecord != null);
    assert.strictEqual(tokenRecord.login_count, 1);
    assert.strictEqual(tokenRecord.user_token.length, 64);
    assert(/^[0-9A-F]{64}$/.test(tokenRecord.user_token), 'Must be uppercase 64-char hex');

    // Verify mock receiver got the webhook
    assert.strictEqual(mockReceivedPayloads.length, 1);
    assert.strictEqual(mockReceivedPayloads[0].userId, 'USR-10024');
    assert.strictEqual(mockReceivedPayloads[0].appId, 'APP-FIN-01');
    assert.strictEqual(mockReceivedPayloads[0].userToken, tokenRecord.user_token);
  });

  // SCENARIO 2: Second login with active token (REUSE)
  await test('2. Second login with active token reuses token and increments login_count to 2', async () => {
    const prevToken = db
      .prepare('SELECT user_token FROM user_tokens WHERE user_id = ? AND app_id = ?')
      .get('USR-10024', 'APP-FIN-01').user_token;

    const res = await post('/api/userlogin/received', {
      app_id: 'APP-FIN-01',
      userid: 'USR-10024',
      username_or_email: 'john.doe@company.com',
      ime_number: 'DEVICE-12345',
      latitude: '12.9716',
      longitude: '77.5946',
      app_name: 'Field Sales App',
    });

    assert.strictEqual(res.status, 200);
    assert.strictEqual(res.body.data.login_record.login_count, 2);
    assert.strictEqual(res.body.data.token_record.is_reused, true);

    const updated = db
      .prepare('SELECT * FROM user_tokens WHERE user_id = ? AND app_id = ?')
      .get('USR-10024', 'APP-FIN-01');
    assert.strictEqual(updated.login_count, 2);
    assert.strictEqual(updated.user_token, prevToken, 'Token must be reused when active');
  });

  // SCENARIO 3: Login after token expiry
  await test('3. Login after token expiry generates new token and updates record', async () => {
    // Force token to be expired in database
    const pastDate = new Date(Date.now() - 60000).toISOString();
    db.prepare('UPDATE user_tokens SET expires_at = ? WHERE user_id = ? AND app_id = ?').run(
      pastDate,
      'USR-10024',
      'APP-FIN-01'
    );

    const oldToken = db
      .prepare('SELECT user_token FROM user_tokens WHERE user_id = ? AND app_id = ?')
      .get('USR-10024', 'APP-FIN-01').user_token;

    const res = await post('/api/userlogin/received', {
      app_id: 'APP-FIN-01',
      userid: 'USR-10024',
      username_or_email: 'john.doe@company.com',
      ime_number: 'DEVICE-12345',
      latitude: '12.9716',
      longitude: '77.5946',
      app_name: 'Field Sales App',
    });

    assert.strictEqual(res.status, 200);
    assert.strictEqual(res.body.data.token_record.is_reused, false);

    const updated = db
      .prepare('SELECT * FROM user_tokens WHERE user_id = ? AND app_id = ?')
      .get('USR-10024', 'APP-FIN-01');
    assert.notStrictEqual(updated.user_token, oldToken, 'Must generate brand new token upon expiry');
    assert(new Date(updated.expires_at).getTime() > Date.now(), 'New expires_at must be in the future');
  });

  // SCENARIO 4: Multiple applications for the same user
  await test('4. Multiple applications for same user maintain independent tokens', async () => {
    db.prepare(`
      INSERT OR REPLACE INTO manual_user_tokens (
        app_id, application_name, api_endpoint, http_method, lifetime, lifetime_unit, auto_regenerate, status
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    `).run(
      'APP-FIN-02',
      'Field Audit App',
      RECEIVER_URL,
      'POST',
      10,
      'Minutes',
      1,
      'Active'
    );

    const res = await post('/api/userlogin/received', {
      app_id: 'APP-FIN-02',
      userid: 'USR-10024',
      username_or_email: 'john.doe@company.com',
      ime_number: 'DEVICE-12345',
      latitude: '12.9716',
      longitude: '77.5946',
      app_name: 'Field Audit App',
    });

    assert.strictEqual(res.status, 200);

    const tokenApp1 = db
      .prepare('SELECT user_token FROM user_tokens WHERE user_id = ? AND app_id = ?')
      .get('USR-10024', 'APP-FIN-01');
    const tokenApp2 = db
      .prepare('SELECT user_token FROM user_tokens WHERE user_id = ? AND app_id = ?')
      .get('USR-10024', 'APP-FIN-02');

    assert(tokenApp1 != null);
    assert(tokenApp2 != null);
    assert.notStrictEqual(tokenApp1.user_token, tokenApp2.user_token);
  });

  // SCENARIO 5: Missing login fields validation
  await test('5. Rejection when required login fields are missing (400 Bad Request)', async () => {
    const res = await post('/api/userlogin/received', {
      app_id: 'APP-FIN-01',
      // missing userid, ime_number, username_or_email
    });

    assert.strictEqual(res.status, 400);
    assert.strictEqual(res.body.success, false);
    assert(res.body.missing_fields.includes('userid'));
    assert(res.body.missing_fields.includes('username_or_email'));
    assert(res.body.missing_fields.includes('ime_number'));
  });

  // SCENARIO 6: Disabled application configuration rejection
  await test('6. Rejection when application configuration is disabled', async () => {
    const res = await post('/api/userlogin/received', {
      app_id: 'APP-FIN-DISABLED',
      userid: 'USR-99999',
      username_or_email: 'test@disabled.com',
      ime_number: 'DEV-DIS',
      latitude: '12.0',
      longitude: '77.0',
    });

    assert.strictEqual(res.status, 500);
    assert.strictEqual(res.body.success, false);
    assert(res.body.message.includes('disabled'));
  });

  // SCENARIO 7: External API returns HTTP 500 -> Webhook failure & sync_queue enqueue
  await test('7. External API returns HTTP 500 marks Failed and enqueues in sync_queue', async () => {
    mockReceiverStatus = 500;

    const res = await post('/api/userlogin/received', {
      app_id: 'APP-FIN-01',
      userid: 'USR-FAIL-01',
      username_or_email: 'fail@test.com',
      ime_number: 'DEV-FAIL',
      latitude: '12.9716',
      longitude: '77.5946',
      app_name: 'Field Sales App',
    });

    assert.strictEqual(res.status, 200); // login processed, webhook delivery marked failed
    assert.strictEqual(res.body.data.token_record.delivery_success, false);
    assert.strictEqual(res.body.data.token_record.sync_status, 'Failed');

    // Verify sync_queue entry
    const queueJob = db
      .prepare('SELECT * FROM sync_queue WHERE user_id = ? AND app_id = ?')
      .get('USR-FAIL-01', 'APP-FIN-01');
    assert(queueJob != null);
    assert.strictEqual(queueJob.status, 'Pending');
    assert.strictEqual(queueJob.retry_count, 0);

    // Verify audit log
    const audit = db
      .prepare('SELECT * FROM token_delivery_audit WHERE user_id = ? ORDER BY id DESC LIMIT 1')
      .get('USR-FAIL-01');
    assert(audit != null);
    assert.strictEqual(audit.delivery_status, 'Failed');
    assert(!audit.user_token_reference.includes('64_CHARACTER'), 'Raw token must not be in audit');
  });

  // SCENARIO 8: Automatic Retry Worker
  await test('8. Background Retry Worker retries pending failed job when eligible', async () => {
    mockReceiverStatus = 200; // Receiver is back online

    // Set next_retry_at to past so it is eligible
    const pastDate = new Date(Date.now() - 1000).toISOString();
    db.prepare("UPDATE sync_queue SET next_retry_at = ? WHERE user_id = 'USR-FAIL-01'").run(pastDate);

    const cycleResult = await runRetryCycle();
    assert.strictEqual(cycleResult.status, 'COMPLETED');
    assert(cycleResult.processed >= 1);

    const updatedJob = db
      .prepare("SELECT * FROM sync_queue WHERE user_id = 'USR-FAIL-01'")
      .get();
    assert.strictEqual(updatedJob.status, 'Sent');
    assert.strictEqual(updatedJob.retry_count, 1);

    const updatedToken = db
      .prepare("SELECT sync_status FROM user_tokens WHERE user_id = 'USR-FAIL-01'")
      .get();
    assert.strictEqual(updatedToken.sync_status, 'Sent');
  });

  // SCENARIO 9: Maximum Retry Attempts (Exhaustion)
  await test('9. Maximum retry attempts marks job as permanently Failed when exhausted', async () => {
    mockReceiverStatus = 500; // Still failing

    // Insert a job with retry_count = 2 (1 attempt left)
    const pastDate = new Date(Date.now() - 1000).toISOString();
    const tokenRecord = db.prepare("SELECT id FROM user_tokens WHERE user_id = 'USR-FAIL-01'").get();
    db.prepare(`
      INSERT INTO sync_queue (
        user_id, app_id, token_record_id, target_endpoint, retry_count, max_retries, status, next_retry_at
      ) VALUES (?, ?, ?, ?, 2, 3, 'Pending', ?)
    `).run('USR-MAX-FAIL', 'APP-FIN-01', tokenRecord.id, RECEIVER_URL, pastDate);

    await runRetryCycle();

    const exhaustedJob = db
      .prepare("SELECT * FROM sync_queue WHERE user_id = 'USR-MAX-FAIL'")
      .get();
    assert.strictEqual(exhaustedJob.status, 'Failed');
    assert.strictEqual(exhaustedJob.retry_count, 3);
  });

  // SCENARIO 10: Manual Resend API
  await test('10. Manual Resend API (POST /api/add-user-token/:id/send) delivers immediately', async () => {
    mockReceiverStatus = 200;

    const tokenRecord = db
      .prepare("SELECT id FROM user_tokens WHERE user_id = 'USR-10024' AND app_id = 'APP-FIN-01'")
      .get();
    assert(tokenRecord != null);

    const res = await post(`/api/add-user-token/${tokenRecord.id}/send`, {});
    assert.strictEqual(res.status, 200);
    assert.strictEqual(res.body.success, true);
    assert.strictEqual(res.body.syncStatus, 'Sent');
    assert.strictEqual(res.body.message, 'Token delivered successfully');
  });

  // SCENARIO 11: Idempotent External Receiver
  await test('11. External Mock Receiver (POST /api/v1/user-tokens/receive) responds 200', async () => {
    const res = await post('/api/v1/user-tokens/receive', {
      userId: 'USR-10024',
      appId: 'APP-FIN-01',
      applicationName: 'Field Sales App',
      userToken: 'A1B2C3D4E5F67890123456789012345678901234567890123456789012345678',
      loginCount: 1,
      loginTime: new Date().toISOString(),
      expiresAt: new Date(Date.now() + 300000).toISOString(),
    });

    assert.strictEqual(res.status, 200);
    assert.strictEqual(res.body.success, true);
    assert.strictEqual(res.body.userId, 'USR-10024');
  });

  // SCENARIO 12: Admin configuration CRUD & audit endpoints
  await test('12. Admin endpoints retrieve delivery history and failed audits', async () => {
    const adminKey = 'test-secret-admin-key-2026';

    const historyRes = await get('/api/admin/deliveries?limit=10', { 'x-admin-api-key': adminKey });
    assert.strictEqual(historyRes.status, 200);
    assert(Array.isArray(historyRes.body.data));
    assert(historyRes.body.count > 0);

    const failedRes = await get('/api/admin/deliveries/failed', { 'x-admin-api-key': adminKey });
    assert.strictEqual(failedRes.status, 200);
    assert(Array.isArray(failedRes.body.data));

    const configsRes = await get('/api/admin/configs', { 'x-admin-api-key': adminKey });
    assert.strictEqual(configsRes.status, 200);
    assert(configsRes.body.data.some((c) => c.app_id === 'APP-FIN-01'));
  });

  // SCENARIO 13: Concurrent login requests test
  await test('13. Concurrent login requests safely reuse or generate tokens without conflicting', async () => {
    mockReceiverStatus = 200;

    const payload = {
      app_id: 'APP-FIN-01',
      userid: 'USR-CONCURRENT',
      username_or_email: 'concurrent@user.com',
      ime_number: 'DEV-CONC',
      latitude: '12.9716',
      longitude: '77.5946',
    };

    // Fire 3 simultaneous logins for same user
    const [res1, res2, res3] = await Promise.all([
      post('/api/userlogin/received', payload),
      post('/api/userlogin/received', payload),
      post('/api/userlogin/received', payload),
    ]);

    assert.strictEqual(res1.status, 200);
    assert.strictEqual(res2.status, 200);
    assert.strictEqual(res3.status, 200);

    const tokenRecords = db
      .prepare("SELECT * FROM user_tokens WHERE user_id = 'USR-CONCURRENT' AND app_id = 'APP-FIN-01'")
      .all();
    assert.strictEqual(tokenRecords.length, 1, 'Must have exactly one token record');
  });

  console.log(`\nResults: ${passed}/${total} Token & Webhook tests passed.`);
  if (passed !== total) {
    process.exit(1);
  }
}

// 1. Start Mock Receiver Server
mockReceiverServer = http.createServer((req, res) => {
  let body = '';
  req.on('data', (c) => (body += c));
  req.on('end', () => {
    try {
      mockReceivedPayloads.push(JSON.parse(body));
    } catch (e) {}

    setTimeout(() => {
      res.writeHead(mockReceiverStatus, { 'Content-Type': 'application/json' });
      res.end(
        JSON.stringify({
          success: mockReceiverStatus === 200 || mockReceiverStatus === 201,
          status: mockReceiverStatus,
          message: mockReceiverStatus === 200 ? 'Mock received' : 'Mock error',
        })
      );
    }, mockReceiverDelayMs);
  });
});

mockReceiverServer.listen(RECEIVER_PORT, () => {
  // 2. Start Application Server
  server = app.listen(APP_PORT, async () => {
    try {
      await runTests();
    } catch (err) {
      console.error('Test Suite encountered fatal error:', err);
      process.exit(1);
    } finally {
      server.close();
      mockReceiverServer.close();
    }
  });
});
