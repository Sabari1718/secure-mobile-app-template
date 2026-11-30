# Secure Location Verification REST API Gateway (Render Production Ready)

Enterprise-grade, standalone REST API backend for device location verification, geofencing, hardware-device binding, temporary access clearance, and security audit logging.

Built with **Node.js (>=22.0.0)**, **Express**, and high-performance **SQLite** (`node:sqlite`). Prepared for production deployment on [Render](https://render.com) with persistent disk support and admin authentication.

---

## 1. Production Architecture Overview

- **Host Binding**: Listens on `0.0.0.0` and `process.env.PORT` (automatically assigned by Render, e.g. `10000`).
- **Health Check**: `GET /health` verifies server uptime and live SQLite database query liveness.
- **Persistent Disk Storage**: Configured via `DB_PATH` or `DATABASE_PATH` to persist SQLite data across deployments and service restarts on Render disks (e.g. `/var/data/secure_location.db`).
- **Admin Authorization**: Administrative endpoints (`POST /api/location/zones`, `POST /api/location/temporary-access`, `GET /api/location/logs`) are guarded by `requireAdminAuth` middleware using timing-safe API key comparison (`X-Admin-Api-Key` or `Authorization: Bearer <key>`).
- **Client Endpoints**: Publicly accessible to the Flutter Mobile App and Web clients with strict payload validation, application ID whitelisting, and device-hardware binding checks.
- **Security Headers**: Includes `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `X-XSS-Protection`, and production `Strict-Transport-Security`.

---

## 2. Environment Variables Reference

| Variable | Required | Default | Description |
|---|---|---|---|
| `PORT` | Auto (Render) | `3000` | Port assigned by Render runtime |
| `HOST` | No | `0.0.0.0` | Host interface binding |
| `NODE_ENV` | Yes (Prod) | `development` | Set to `production` on Render |
| `DB_PATH` | Recommended | `./data/secure_location.db` | Absolute or relative path to persistent SQLite database file (on Render: `/var/data/secure_location.db`) |
| `ADMIN_API_KEY` | Yes (Prod) | _None_ | Cryptographic secret for admin endpoints (auto-generated in `render.yaml`) |
| `CORS_ORIGIN` | No | `*` | Allowed CORS origins (`*` or comma-separated list of web origins) |
| `DEFAULT_RADIUS_METERS` | No | `200` | Fallback geofence boundary radius in meters |
| `TEMP_ACCESS_DURATION_MINUTES` | No | `60` | Default duration for temporary access clearances |
| `SESSION_VALIDITY_MINUTES` | No | `60` | Session validity window granted upon successful verification |
| `ALLOWED_APP_IDS` | No | `SECURE_APP,SECURE_BANKING_APP_V1,SECURE_WEB_PORTAL` | Whitelisted application identifiers |

---

## 3. GitHub & Render Deployment Instructions

### Step 1: Push Code to GitHub
Ensure the project is committed to your GitHub repository:
```bash
git add .
git commit -m "feat(backend): configure Render production deployment with persistent disk and auth"
git push origin main
```
> **Security Notice**: `.gitignore` is already configured to prevent `.env` and `*.db` files from being committed.

---

### Step 2: Deploy on Render

You can deploy using either **Render Blueprints (Infrastructure as Code)** or the **Render Dashboard UI**.

#### Option A: Deploy via Render Blueprint (Recommended)
1. Log in to your [Render Dashboard](https://dashboard.render.com/).
2. Click **New +** > **Blueprint**.
3. Connect your GitHub repository.
4. Render detects the `backend/render.yaml` specification:
   - Service Name: `secure-location-api`
   - Runtime: `Node`
   - Root Directory: `backend`
   - Build Command: `npm install`
   - Start Command: `npm start`
   - Health Check Path: `/health`
   - Persistent Disk: `secure-location-data` mounted at `/var/data` (1 GB)
   - Environment Variables: Pre-configured with automatic generation for `ADMIN_API_KEY`.
5. Click **Apply**. Render will provision the disk, build the service, and deploy.

> **Note on Persistent Disks**: On Render, Persistent Disks require a paid plan (Starter instance, $7/mo + $0.25/GB disk). If deploying on Render's **Free Tier**, omit the disk section in `render.yaml` or unset `DB_PATH`; SQLite will operate using ephemeral container storage.

#### Option B: Deploy Manually via Render Dashboard
1. Go to **Render Dashboard** > **New +** > **Web Service**.
2. Select **Build and deploy from a Git repository** and pick your repo.
3. Configure settings:
   - **Name**: `secure-location-api`
   - **Region**: Choose closest to your users (e.g., Oregon, Frankfurt, Singapore)
   - **Branch**: `main`
   - **Root Directory**: `backend`
   - **Runtime**: `Node`
   - **Build Command**: `npm install`
   - **Start Command**: `npm start`
4. Under **Advanced** > **Health Check Path**, enter:
   ```
   /health
   ```
5. If using a **Persistent Disk** (Starter plan or higher):
   - Scroll down to **Disks** > **Add Disk**.
   - **Name**: `secure-location-data`
   - **Mount Path**: `/var/data`
   - **Size**: `1 GB`
6. Add **Environment Variables**:
   - `NODE_ENV` = `production`
   - `HOST` = `0.0.0.0`
   - `DB_PATH` = `/var/data/secure_location.db` (or `./data/secure_location.db` if on free tier)
   - `ADMIN_API_KEY` = `<Generate a 32+ character random secret>`
   - `CORS_ORIGIN` = `*`
   - `ALLOWED_APP_IDS` = `SECURE_APP,SECURE_BANKING_APP_V1,SECURE_WEB_PORTAL`
7. Click **Create Web Service**.

---

### Step 3: Verify the Live Deployment

Once Render finishes building, you will receive a unique URL (e.g. `https://<service-name>.onrender.com`).

#### 1. Verify Health Check
```bash
curl https://<your-service-name>.onrender.com/health
```
**Expected Response**:
```json
{
  "status": "HEALTHY",
  "database": "CONNECTED",
  "service": "Secure Location Verification Gateway",
  "environment": "production",
  "timestamp": "2026-11-27T00:10:00.000Z",
  "uptime_seconds": 25,
  "version": "1.0.0"
}
```

#### 2. Verify Client Location Verification (In-Perimeter)

**Via POST (JSON Body):**
```bash
curl -X POST https://<your-service-name>.onrender.com/api/location/verify \
  -H "Content-Type: application/json" \
  -d '{
    "user_id": "USER001",
    "mobile_id": "REGISTERED_DEVICE_ID",
    "app_id": "SECURE_APP",
    "latitude": 11.0168,
    "longitude": 76.9558,
    "accuracy": 10.0,
    "timestamp": "2026-11-27T00:10:00.000Z"
  }'
```

**Via GET (Browser URL / Query Parameters):**
```bash
curl "https://<your-service-name>.onrender.com/api/location/verify?user_id=USER001&mobile_id=REGISTERED_DEVICE_ID&app_id=SECURE_APP&latitude=11.0168&longitude=76.9558"
```
Or paste directly in your browser:
`http://localhost:3000/api/location/verify?user_id=USER001&mobile_id=REGISTERED_DEVICE_ID&app_id=SECURE_APP&latitude=11.0168&longitude=76.9558`
**Expected Response (`200 OK`)**:
```json
{
  "success": true,
  "location_verified": true,
  "access_granted": true,
  "message": "Location verified within authorized perimeter: Corporate Headquarters (Primary Zone)",
  "location_name": "Corporate Headquarters (Primary Zone)",
  "distance": 0.0,
  "access_type": "PERMANENT_ZONE",
  "validity": "Valid for 60 minutes",
  "valid_until": "2026-11-27T01:10:00.000Z",
  "audit_id": 1
}
```

#### 3. Test Admin Protected Endpoint with `X-Admin-Api-Key`
```bash
# Grant temporary clearance for off-site audit (Requires Admin Auth)
curl -X POST https://<your-service-name>.onrender.com/api/location/temporary-access \
  -H "Content-Type: application/json" \
  -H "X-Admin-Api-Key: <your-admin-api-key>" \
  -d '{
    "user_id": "USER001",
    "mobile_id": "REGISTERED_DEVICE_ID",
    "latitude": 13.0827,
    "longitude": 80.2707,
    "radius_meters": 500,
    "reason": "Emergency Branch Review",
    "duration_minutes": 60
  }'
```

#### 4. Test Audit Log Trail
```bash
curl -H "X-Admin-Api-Key: <your-admin-api-key>" \
  "https://<your-service-name>.onrender.com/api/location/logs?user_id=USER001&limit=5"
```

---

## 4. Connecting the Flutter App to Render

To connect your Flutter mobile or web application to your live Render backend, compile or run with `--dart-define`:

```bash
flutter run --dart-define=API_BASE_URL=https://<your-service-name>.onrender.com/api
```

Or build a release APK / Web bundle:
```bash
flutter build apk --dart-define=API_BASE_URL=https://<your-service-name>.onrender.com/api
```

The Flutter app automatically uses this endpoint and performs real-time location verification against your deployed cloud backend.
