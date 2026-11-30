const db = require('../database');
const { getApplicationConfig } = require('../services/tokenService');
const { deliverTokenWebhook } = require('../services/webhookService');

let retryIntervalTimer = null;
let isCycleRunning = false;

const RETRY_INTERVAL_MS = 5 * 60 * 1000; // 5 minutes

/**
 * Runs a single retry cycle over pending jobs in sync_queue.
 * Exported for deterministic unit and integration testing.
 */
async function runRetryCycle() {
  if (isCycleRunning) {
    return { processed: 0, status: 'SKIPPED_ALREADY_RUNNING' };
  }

  isCycleRunning = true;
  let processedCount = 0;
  const now = new Date();
  const nowIso = now.toISOString();

  try {
    // 1. Fetch eligible pending retry jobs whose next_retry_at has arrived
    const eligibleJobs = db
      .prepare(`
        SELECT * FROM sync_queue
        WHERE status = 'Pending'
          AND retry_count < max_retries
          AND datetime(next_retry_at) <= datetime(?)
        ORDER BY id ASC
        LIMIT 20
      `)
      .all(nowIso);

    for (const job of eligibleJobs) {
      processedCount++;

      // Lock job to avoid concurrent double-processing
      db.prepare(`UPDATE sync_queue SET status = 'Processing', updated_at = ? WHERE id = ?`).run(nowIso, job.id);

      const tokenRecord = db.prepare('SELECT * FROM user_tokens WHERE id = ?').get(job.token_record_id);
      const appConfig = getApplicationConfig(job.app_id);

      if (!tokenRecord || !appConfig || appConfig.status !== 'Active') {
        // Unrecoverable state or disabled app config -> fail job
        db.prepare(`
          UPDATE sync_queue
          SET status = 'Failed', last_error = 'Token record missing or application config disabled', updated_at = ?
          WHERE id = ?
        `).run(nowIso, job.id);
        continue;
      }

      const nextRetryCount = (job.retry_count || 0) + 1;

      try {
        const deliveryResult = await deliverTokenWebhook(tokenRecord, appConfig);

        if (deliveryResult.deliverySuccess) {
          // Success: mark job completed
          db.prepare(`
            UPDATE sync_queue
            SET status = 'Sent', retry_count = ?, updated_at = ?
            WHERE id = ?
          `).run(nextRetryCount, nowIso, job.id);

          db.prepare(`
            UPDATE user_tokens
            SET sync_status = 'Sent', updated_at = ?
            WHERE id = ?
          `).run(nowIso, tokenRecord.id);
        } else {
          // Failure: check if max retries reached
          handleJobFailure(job, nextRetryCount, deliveryResult.errorMessage || 'Webhook delivery failed', now);
        }
      } catch (err) {
        handleJobFailure(job, nextRetryCount, err.message, now);
      }
    }
  } catch (error) {
    console.error('[Retry Worker Error]:', error.message);
  } finally {
    isCycleRunning = false;
  }

  return { processed: processedCount, status: 'COMPLETED' };
}

/**
 * Handles job failure, backoff calculation, and exhaustion transitions.
 */
function handleJobFailure(job, newRetryCount, errorMessage, currentDate) {
  const nowIso = currentDate.toISOString();

  if (newRetryCount >= (job.max_retries || 3)) {
    // Max retries reached -> Mark as FAILED
    db.prepare(`
      UPDATE sync_queue
      SET status = 'Failed', retry_count = ?, last_error = ?, updated_at = ?
      WHERE id = ?
    `).run(newRetryCount, errorMessage, nowIso, job.id);

    db.prepare(`
      UPDATE user_tokens
      SET sync_status = 'Failed', updated_at = ?
      WHERE id = ?
    `).run(nowIso, job.token_record_id);
  } else {
    // Schedule next retry in 5 minutes (or exponential backoff)
    const nextIntervalMinutes = 5 * Math.pow(2, newRetryCount - 1); // 5m, 10m...
    const nextRetryAt = new Date(currentDate.getTime() + nextIntervalMinutes * 60 * 1000).toISOString();

    db.prepare(`
      UPDATE sync_queue
      SET status = 'Pending', retry_count = ?, next_retry_at = ?, last_error = ?, updated_at = ?
      WHERE id = ?
    `).run(newRetryCount, nextRetryAt, errorMessage, nowIso, job.id);
  }
}

/**
 * Starts the scheduled background retry worker (every 5 minutes).
 */
function startRetryWorker(intervalMs = RETRY_INTERVAL_MS) {
  if (retryIntervalTimer) return;
  console.log(`[Retry Worker]: Started background retry worker (interval: ${intervalMs / 1000}s).`);
  retryIntervalTimer = setInterval(() => {
    runRetryCycle().catch((err) => console.error('[Retry Worker Cycle Error]:', err));
  }, intervalMs);
}

/**
 * Stops the background retry worker cleanly on process termination or in test runners.
 */
function stopRetryWorker() {
  if (retryIntervalTimer) {
    clearInterval(retryIntervalTimer);
    retryIntervalTimer = null;
    console.log('[Retry Worker]: Stopped background retry worker.');
  }
}

module.exports = {
  runRetryCycle,
  startRetryWorker,
  stopRetryWorker,
};
