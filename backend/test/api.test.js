const http = require('node:http');
process.env.ADMIN_API_KEY = 'test-secret-admin-key-2026';
const app = require('../src/server');

let server;
const PORT = 3001;
const BASE_URL = `http://localhost:${PORT}`;
const ADMIN_KEY = 'test-secret-admin-key-2026';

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
      {
        headers,
      },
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

function assert(condition, message) {
  if (!condition) {
    throw new Error(`Assertion failed: ${message}`);
  }
}

async function runTests() {
  console.log('--- Starting Location Verification REST API Test Suite ---');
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

  await test('1. Health check returns healthy and database connected', async () => {
    const res = await get('/health');
    assert(res.status === 200, `Expected 200, got ${res.status}`);
    assert(res.body.status === 'HEALTHY', 'Status must be HEALTHY');
    assert(res.body.database === 'CONNECTED', 'Database must be CONNECTED');
  });

  await test('2. Successful verification inside Corporate HQ geofence (Client API)', async () => {
    const res = await post('/api/location/verify', {
      user_id: 'USER001',
      mobile_id: 'REGISTERED_DEVICE_ID',
      app_id: 'SECURE_APP',
      latitude: 11.0168,
      longitude: 76.9558,
      accuracy: 12.0,
      timestamp: new Date().toISOString(),
    });

    assert(res.status === 200, `Expected 200, got ${res.status}`);
    assert(res.body.success === true, 'Success must be true');
    assert(res.body.location_verified === true, 'Location verified must be true');
    assert(res.body.access_granted === true, 'Access granted must be true');
    assert(
      res.body.location_name.includes('Corporate Headquarters'),
      'Must match Corporate Headquarters'
    );
    assert(res.body.distance <= 10.0, 'Distance must be <= 10m');
    assert(res.body.valid_until != null, 'Must provide valid_until session expiry');
    assert(
      res.body.validity.includes('60 minutes'),
      'Must specify 60-minute validity'
    );
  });

  await test('3. Rejection when coordinates are outside any authorized geofence', async () => {
    const res = await post('/api/location/verify', {
      user_id: 'USER001',
      mobile_id: 'REGISTERED_DEVICE_ID',
      app_id: 'SECURE_APP',
      latitude: 28.6139, // Coordinates outside geofence (New Delhi)
      longitude: 77.2090,
      accuracy: 10.0,
      timestamp: new Date().toISOString(),
    });

    assert(res.status === 403, `Expected 403, got ${res.status}`);
    assert(res.body.success === false, 'Success must be false');
    assert(res.body.access_granted === false, 'Access granted must be false');
    assert(res.body.error_code === 'OUT_OF_GEOFENCE', 'Must report OUT_OF_GEOFENCE');
    assert(res.body.distance > 1000, 'Distance must be > 1000m');
  });

  await test('4. Rejection when device ID is not bound to user ID', async () => {
    const res = await post('/api/location/verify', {
      user_id: 'USER001',
      mobile_id: 'UNAUTHORIZED_ROGUE_PHONE',
      app_id: 'SECURE_APP',
      latitude: 11.0168,
      longitude: 76.9558,
    });

    assert(res.status === 403, `Expected 403, got ${res.status}`);
    assert(res.body.access_granted === false, 'Access must be denied');
    assert(
      res.body.error_code === 'DEVICE_UNREGISTERED',
      'Must report DEVICE_UNREGISTERED'
    );
  });

  await test('5. Rejection when user ID does not exist', async () => {
    const res = await post('/api/location/verify', {
      user_id: 'NON_EXISTENT_USER_999',
      mobile_id: 'REGISTERED_DEVICE_ID',
      app_id: 'SECURE_APP',
      latitude: 11.0168,
      longitude: 76.9558,
    });

    assert(res.status === 403, `Expected 403, got ${res.status}`);
    assert(res.body.error_code === 'USER_NOT_FOUND', 'Must report USER_NOT_FOUND');
  });

  await test('6. Rejection when App ID is unauthorized', async () => {
    const res = await post('/api/location/verify', {
      user_id: 'USER001',
      mobile_id: 'REGISTERED_DEVICE_ID',
      app_id: 'UNAUTHORIZED_MALICIOUS_APP',
      latitude: 11.0168,
      longitude: 76.9558,
    });

    assert(res.status === 400, `Expected 400, got ${res.status}`);
    assert(res.body.error_code === 'INVALID_PAYLOAD', 'Must report INVALID_PAYLOAD');
  });

  await test('7. Security: Rejection when calling admin endpoints without Admin API Key', async () => {
    const res = await post('/api/location/zones', {
      name: 'Unauthorized Rogue Zone',
      code: 'ROGUE-01',
      latitude: 10.0,
      longitude: 70.0,
    });

    assert(res.status === 401, `Expected 401 Unauthorized, got ${res.status}`);
    assert(
      res.body.error_code === 'UNAUTHORIZED_ADMIN',
      'Must return UNAUTHORIZED_ADMIN'
    );
  });

  await test('8. Security: Rejection when calling admin endpoints with INVALID Admin API Key', async () => {
    const res = await post(
      '/api/location/temporary-access',
      {
        user_id: 'USER001',
        mobile_id: 'REGISTERED_DEVICE_ID',
        latitude: 15.0,
        longitude: 75.0,
      },
      { 'x-admin-api-key': 'WRONG_INVALID_SECRET_KEY' }
    );

    assert(res.status === 401, `Expected 401 Unauthorized, got ${res.status}`);
    assert(
      res.body.error_code === 'UNAUTHORIZED_ADMIN',
      'Must return UNAUTHORIZED_ADMIN'
    );
  });

  await test('9. Temporary Location Access with 60-minute expiry (Authorized Admin)', async () => {
    const remoteLat = 13.0827;
    const remoteLon = 80.2707;

    // Step A: Grant 60-minute temporary pass with valid Admin API Key
    const grantRes = await post(
      '/api/location/temporary-access',
      {
        user_id: 'USER001',
        mobile_id: 'REGISTERED_DEVICE_ID',
        latitude: remoteLat,
        longitude: remoteLon,
        radius_meters: 500,
        reason: 'Urgent Client Site Audit',
        duration_minutes: 60,
      },
      { 'x-admin-api-key': ADMIN_KEY }
    );

    assert(grantRes.status === 201, `Expected 201, got ${grantRes.status}`);
    assert(
      grantRes.body.temporary_access.expires_at != null,
      'Must provide expires_at'
    );

    // Step B: Verify at the temporary location -> must now SUCCEED
    const verifyRes = await post('/api/location/verify', {
      user_id: 'USER001',
      mobile_id: 'REGISTERED_DEVICE_ID',
      app_id: 'SECURE_APP',
      latitude: remoteLat,
      longitude: remoteLon,
      accuracy: 15.0,
      timestamp: new Date().toISOString(),
    });

    assert(verifyRes.status === 200, `Expected 200, got ${verifyRes.status}`);
    assert(verifyRes.body.access_granted === true, 'Access granted must be true');
    assert(
      verifyRes.body.access_type === 'TEMPORARY_ACCESS',
      'Access type must be TEMPORARY_ACCESS'
    );
    assert(
      verifyRes.body.validity.includes('remaining'),
      'Must report remaining validity'
    );
  });

  await test('10. Audit log inspection with Admin API Key', async () => {
    const res = await get('/api/location/logs?user_id=USER001&limit=5', {
      'x-admin-api-key': ADMIN_KEY,
    });
    assert(res.status === 200, `Expected 200, got ${res.status}`);
    assert(res.body.logs.length > 0, 'Audit logs must contain recorded attempts');
    assert(res.body.logs[0].user_id === 'USER001', 'Log must match user_id');
  });

  console.log(`\nResults: ${passed}/${total} backend tests passed.`);
  if (passed !== total) {
    process.exit(1);
  }
}

// Start temporary test server
server = app.listen(PORT, async () => {
  try {
    await runTests();
  } catch (e) {
    console.error('Test suite failed:', e);
    process.exit(1);
  } finally {
    server.close();
  }
});
