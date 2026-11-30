const http = require('node:http');
const https = require('node:https');
const crypto = require('node:crypto');
const db = require('../database');
const { maskTokenForAudit } = require('./tokenService');

const DEFAULT_TIMEOUT_MS = 8000;
const RETRY_INTERVAL_MINUTES = 5;

/**
 * Validates a target URL against SSRF vulnerabilities.
 * In production mode, enforces HTTPS and prohibits private/loopback IP address ranges.
 */
function validateTargetUrl(rawUrl) {
  if (!rawUrl || typeof rawUrl !== 'string') {
    throw new Error('Target endpoint URL is missing or invalid.');
  }

  let parsed;
  try {
    parsed = new URL(rawUrl.trim());
  } catch (err) {
    throw new Error(`Invalid URL format: "${rawUrl}"`);
  }

  const isProduction = process.env.NODE_ENV === 'production';
  const hostname = parsed.hostname.toLowerCase();

  // If in strict production mode and not testing locally, require HTTPS
  if (isProduction && !process.env.ALLOW_INSECURE_WEBHOOKS) {
    if (parsed.protocol !== 'https:') {
      throw new Error(`Security Policy: Webhook endpoint must use HTTPS in production. Provided: "${parsed.protocol}"`);
    }

    // SSRF Check: Prohibit localhost, loopback, and standard private IP subnets
    const isPrivate =
      hostname === 'localhost' ||
      hostname === '127.0.0.1' ||
      hostname === '::1' ||
      hostname.startsWith('10.') ||
      hostname.startsWith('192.168.') ||
      /^172\.(1[6-9]|2\d|3[01])\./.test(hostname);

    if (isPrivate) {
      throw new Error(`Security Policy: SSRF protection blocked connection to private host "${hostname}".`);
    }
  }

  return parsed;
}

/**
 * Dispatches an outbound webhook payload to the target endpoint.
 */
function sendHttpRequest({ url, method = 'POST', payload, headers = {}, timeoutMs = DEFAULT_TIMEOUT_MS }) {
  return new Promise((resolve, reject) => {
    const parsed = new URL(url);
    const isHttps = parsed.protocol === 'https:';
    const client = isHttps ? https : http;

    const payloadData = typeof payload === 'string' ? payload : JSON.stringify(payload);

    const options = {
      protocol: parsed.protocol,
      hostname: parsed.hostname,
      port: parsed.port || (isHttps ? 443 : 80),
      path: parsed.pathname + parsed.search,
      method: (method || 'POST').toUpperCase(),
      headers: {
        'Content-Type': 'application/json',
        'Content-Length': Buffer.byteLength(payloadData),
        'User-Agent': 'Secure-Mobile-App-Webhook-Engine/1.0',
        ...headers,
      },
      timeout: timeoutMs,
    };

    const req = client.request(options, (res) => {
      let body = '';
      res.on('data', (chunk) => {
        body += chunk;
      });
      res.on('end', () => {
        resolve({
          status: res.statusCode,
          headers: res.headers,
          body,
        });
      });
    });

    req.on('timeout', () => {
      req.destroy();
      reject(new Error(`Webhook request timed out after ${timeoutMs}ms.`));
    });

    req.on('error', (err) => {
      reject(err);
    });

    req.write(payloadData);
    req.end();
  });
}

/**
 * Generates HMAC-SHA256 signature for webhook payload authenticity.
 */
function generateWebhookSignature(payloadString, secretKey) {
  const secret = secretKey || process.env.ADMIN_API_KEY || 'default-webhook-secret';
  return crypto.createHmac('sha256', secret).update(payloadString).digest('hex');
}

/**
 * Delivers token to target endpoint, writes audit log, and manages sync queue.
 */
async function deliverTokenWebhook(tokenRecord, appConfig) {
  const now = new Date();
  const nowIso = now.toISOString();

  const endpoint = (appConfig.api_endpoint || '').trim();
  const method = (appConfig.http_method || 'POST').trim().toUpperCase();

  // Construct outbound payload
  const payload = {
    userId: tokenRecord.user_id,
    appId: tokenRecord.app_id,
    applicationName: tokenRecord.application_name || appConfig.application_name || tokenRecord.app_id,
    userToken: tokenRecord.user_token || tokenRecord.token,
    loginCount: tokenRecord.login_count || 1,
    loginTime: tokenRecord.login_time || nowIso,
    expiresAt: tokenRecord.expires_at,
  };

  const payloadString = JSON.stringify(payload);
  const tokenMaskedRef = maskTokenForAudit(payload.userToken);

  let responseStatus = null;
  let responseBody = null;
  let deliverySuccess = false;
  let errorMessage = null;

  try {
    validateTargetUrl(endpoint);

    const signature = generateWebhookSignature(payloadString);
    const headers = {
      'X-Webhook-Signature': signature,
      'X-App-Id': tokenRecord.app_id,
      'X-User-Id': tokenRecord.user_id,
    };

    const response = await sendHttpRequest({
      url: endpoint,
      method,
      payload: payloadString,
      headers,
      timeoutMs: DEFAULT_TIMEOUT_MS,
    });

    responseStatus = response.status;
    responseBody = response.body ? String(response.body).slice(0, 2048) : '';

    if (responseStatus === 200 || responseStatus === 201) {
      deliverySuccess = true;
    } else {
      errorMessage = `External API returned HTTP ${responseStatus}`;
    }
  } catch (err) {
    deliverySuccess = false;
    errorMessage = err.message;
    responseBody = String(err.message).slice(0, 1024);
  }

  const deliveryStatus = deliverySuccess ? 'Sent' : 'Failed';

  // 1. Record Audit Log (privacy-safe masked token reference)
  db.prepare(`
    INSERT INTO token_delivery_audit (
      user_id, app_id, user_token_reference, endpoint_url, request_payload,
      response_status, response_body, delivery_status, retry_count, sent_time, created_at
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    tokenRecord.user_id,
    tokenRecord.app_id,
    tokenMaskedRef,
    endpoint,
    JSON.stringify({
      userId: payload.userId,
      appId: payload.appId,
      applicationName: payload.applicationName,
      userToken: tokenMaskedRef, // Masked in audit
      loginCount: payload.loginCount,
      loginTime: payload.loginTime,
      expiresAt: payload.expiresAt,
    }),
    responseStatus,
    responseBody,
    deliveryStatus,
    0,
    deliverySuccess ? nowIso : null,
    nowIso
  );

  // 2. Update user_tokens sync_status
  db.prepare(`
    UPDATE user_tokens
    SET sync_status = ?, updated_at = ?
    WHERE id = ?
  `).run(deliveryStatus, nowIso, tokenRecord.id);

  // 3. Queue Management
  if (deliverySuccess) {
    // Mark any pending queue jobs for this token as Sent
    db.prepare(`
      UPDATE sync_queue
      SET status = 'Sent', updated_at = ?
      WHERE token_record_id = ? AND status IN ('Pending', 'Processing')
    `).run(nowIso, tokenRecord.id);
  } else {
    // Check if job already exists in sync_queue
    const existingJob = db
      .prepare("SELECT id, retry_count FROM sync_queue WHERE token_record_id = ? AND status = 'Pending'")
      .get(tokenRecord.id);

    const nextRetryDate = new Date(now.getTime() + RETRY_INTERVAL_MINUTES * 60 * 1000).toISOString();

    if (existingJob) {
      db.prepare(`
        UPDATE sync_queue
        SET last_error = ?, next_retry_at = ?, updated_at = ?
        WHERE id = ?
      `).run(errorMessage, nextRetryDate, nowIso, existingJob.id);
    } else {
      db.prepare(`
        INSERT INTO sync_queue (
          user_id, app_id, token_record_id, target_endpoint, retry_count,
          max_retries, status, next_retry_at, last_error, created_at, updated_at
        ) VALUES (?, ?, ?, ?, 0, 3, 'Pending', ?, ?, ?, ?)
      `).run(
        tokenRecord.user_id,
        tokenRecord.app_id,
        tokenRecord.id,
        endpoint,
        nextRetryDate,
        errorMessage,
        nowIso,
        nowIso
      );
    }
  }

  return {
    deliverySuccess,
    deliveryStatus,
    responseStatus,
    responseBody,
    errorMessage,
  };
}

module.exports = {
  validateTargetUrl,
  sendHttpRequest,
  generateWebhookSignature,
  deliverTokenWebhook,
};
