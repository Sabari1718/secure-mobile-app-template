/**
 * ==============================================================================
 * SECURE APPGATE - ENTERPRISE GEOFENCE FRONTEND CONTROLLER
 * ==============================================================================
 */

const API_BASE_URL = window.location.origin.includes('http') && !window.location.origin.includes('file://')
  ? window.location.origin
  : 'https://secureapp.circuitpointcare.com';

// Global State
let targetCategory = 'TRAFFIC LIGHTS';
let currentPhotoTiles = [];
let selectedPhotoIndices = new Set();
let activeUser = {
  user_id: '4995251182',
  user_main_id: '4995251182',
  mobile_id: 'REGISTERED_DEVICE_ID',
  app_id: 'SECUREAPP-44735',
  latitude: 11.0168,
  longitude: 76.9558,
  accuracy: 12.0,
};

// DOM Elements
const loginView = document.getElementById('loginView');
const homeView = document.getElementById('homeView');
const loginForm = document.getElementById('loginForm');
const identifierInput = document.getElementById('identifierInput');
const passwordInput = document.getElementById('passwordInput');
const photoGrid = document.getElementById('photoGrid');
const targetCategoryText = document.getElementById('targetCategoryText');
const selectedCountBadge = document.getElementById('selectedCountBadge');
const togglePasswordBtn = document.getElementById('togglePasswordBtn');
const refreshCaptchaBtn = document.getElementById('refreshCaptchaBtn');
const loginAlert = document.getElementById('loginAlert');
const loginAlertText = document.getElementById('loginAlertText');
const testFillBtn = document.getElementById('testFillBtn');
const logoutBtn = document.getElementById('logoutBtn');

// Dashboard Elements
const liveLatEl = document.getElementById('liveLat');
const liveLonEl = document.getElementById('liveLon');
const liveAccEl = document.getElementById('liveAcc');
const liveDeviceEl = document.getElementById('liveDevice');
const btnAcquireGps = document.getElementById('btnAcquireGps');
const btnVerifyLocation = document.getElementById('btnVerifyLocation');
const verifyResultCard = document.getElementById('verifyResultCard');
const resultStatusIcon = document.getElementById('resultStatusIcon');
const resultTitle = document.getElementById('resultTitle');
const resultMessage = document.getElementById('resultMessage');
const resDistanceBadge = document.getElementById('resDistanceBadge');
const resValidityBadge = document.getElementById('resValidityBadge');
const resAuditBadge = document.getElementById('resAuditBadge');

// Location Profile Elements
const primNameEl = document.getElementById('primName');
const primCodeEl = document.getElementById('primCode');
const primCoordsEl = document.getElementById('primCoords');
const primRadiusEl = document.getElementById('primRadius');
const additionalCountBadge = document.getElementById('additionalCountBadge');
const additionalLocationsContainer = document.getElementById('additionalLocationsContainer');
const addLocationForm = document.getElementById('addLocationForm');
const switchLocSelect = document.getElementById('switchLocSelect');
const btnApplyPrimary = document.getElementById('btnApplyPrimary');

/* ==============================================================================
   1. 9-PHOTO SECURITY CAPTCHA GENERATOR & INTERACTION
   ============================================================================== */

const CAPTCHA_CATEGORIES = [
  { name: 'TRAFFIC LIGHTS', type: 'trafficLight' },
  { name: 'CARS / VEHICLES', type: 'car' },
  { name: 'FIRE HYDRANTS', type: 'hydrant' },
  { name: 'BICYCLES', type: 'bicycle' },
];

function drawPhotoTileCanvas(canvas, type) {
  const ctx = canvas.getContext('2d');
  const w = canvas.width;
  const h = canvas.height;

  // Sky & Road
  const grad = ctx.createLinearGradient(0, 0, 0, h);
  grad.addColorStop(0, '#60a5fa');
  grad.addColorStop(0.55, '#93c5fd');
  grad.addColorStop(0.56, '#334155');
  grad.addColorStop(1, '#1e293b');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, w, h);

  if (type === 'trafficLight') {
    ctx.fillStyle = '#1e293b';
    ctx.fillRect(w * 0.46, h * 0.25, w * 0.08, h * 0.75);
    ctx.fillStyle = '#0f172a';
    ctx.fillRect(w * 0.35, h * 0.12, w * 0.30, h * 0.54);
    // Red Light
    ctx.fillStyle = '#ef4444';
    ctx.beginPath();
    ctx.arc(w * 0.5, h * 0.22, w * 0.08, 0, Math.PI * 2);
    ctx.fill();
    // Yellow Light
    ctx.fillStyle = '#78350f';
    ctx.beginPath();
    ctx.arc(w * 0.5, h * 0.39, w * 0.08, 0, Math.PI * 2);
    ctx.fill();
    // Green Light
    ctx.fillStyle = '#064e3b';
    ctx.beginPath();
    ctx.arc(w * 0.5, h * 0.56, w * 0.08, 0, Math.PI * 2);
    ctx.fill();
  } else if (type === 'car') {
    ctx.fillStyle = '#dc2626';
    ctx.beginPath();
    ctx.moveTo(w * 0.12, h * 0.72);
    ctx.lineTo(w * 0.88, h * 0.72);
    ctx.lineTo(w * 0.85, h * 0.62);
    ctx.lineTo(w * 0.68, h * 0.60);
    ctx.lineTo(w * 0.56, h * 0.46);
    ctx.lineTo(w * 0.32, h * 0.46);
    ctx.lineTo(w * 0.22, h * 0.60);
    ctx.lineTo(w * 0.12, h * 0.64);
    ctx.closePath();
    ctx.fill();
    ctx.fillStyle = '#cbd5e1';
    ctx.fillRect(w * 0.34, h * 0.48, w * 0.24, h * 0.10);
    ctx.fillStyle = '#0f172a';
    ctx.beginPath();
    ctx.arc(w * 0.28, h * 0.74, w * 0.09, 0, Math.PI * 2);
    ctx.arc(w * 0.72, h * 0.74, w * 0.09, 0, Math.PI * 2);
    ctx.fill();
  } else if (type === 'hydrant') {
    ctx.fillStyle = '#64748b';
    ctx.fillRect(0, h * 0.75, w, h * 0.25);
    ctx.fillStyle = '#b91c1c';
    ctx.fillRect(w * 0.38, h * 0.42, w * 0.24, h * 0.40);
    ctx.beginPath();
    ctx.arc(w * 0.50, h * 0.42, w * 0.14, Math.PI, 0);
    ctx.fill();
    ctx.fillStyle = '#f59e0b';
    ctx.beginPath();
    ctx.arc(w * 0.50, h * 0.55, w * 0.07, 0, Math.PI * 2);
    ctx.fill();
  } else {
    ctx.strokeStyle = '#38bdf8';
    ctx.lineWidth = 3;
    ctx.beginPath();
    ctx.arc(w * 0.26, h * 0.70, w * 0.14, 0, Math.PI * 2);
    ctx.arc(w * 0.74, h * 0.70, w * 0.14, 0, Math.PI * 2);
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(w * 0.26, h * 0.70);
    ctx.lineTo(w * 0.48, h * 0.70);
    ctx.lineTo(w * 0.40, h * 0.50);
    ctx.lineTo(w * 0.26, h * 0.70);
    ctx.lineTo(w * 0.66, h * 0.50);
    ctx.lineTo(w * 0.74, h * 0.70);
    ctx.stroke();
  }
}

function renderPhotoCaptcha() {
  if (!photoGrid) return;
  photoGrid.innerHTML = '';
  selectedPhotoIndices.clear();
  updateSelectedCount();

  const chosenCat = CAPTCHA_CATEGORIES[Math.floor(Math.random() * CAPTCHA_CATEGORIES.length)];
  targetCategory = chosenCat.name;
  if (targetCategoryText) {
    targetCategoryText.textContent = targetCategory;
  }

  const otherTypes = CAPTCHA_CATEGORIES.filter(c => c.name !== chosenCat.name).map(c => c.type);

  const targetIndices = new Set();
  const targetCount = 3 + Math.floor(Math.random() * 2);
  while (targetIndices.size < targetCount) {
    targetIndices.add(Math.floor(Math.random() * 9));
  }

  currentPhotoTiles = [];
  for (let i = 0; i < 9; i++) {
    const isTarget = targetIndices.has(i);
    const type = isTarget ? chosenCat.type : otherTypes[Math.floor(Math.random() * otherTypes.length)];
    currentPhotoTiles.push({ index: i, type, isTarget });

    const tile = document.createElement('div');
    tile.className = 'photo-tile';
    tile.dataset.index = i;

    const canvas = document.createElement('canvas');
    canvas.width = 100;
    canvas.height = 100;
    drawPhotoTileCanvas(canvas, type);

    const checkBadge = document.createElement('div');
    checkBadge.className = 'check-badge';
    checkBadge.textContent = '✓';

    const numLabel = document.createElement('span');
    numLabel.className = 'tile-num';
    numLabel.textContent = `#${i + 1}`;

    tile.appendChild(canvas);
    tile.appendChild(checkBadge);
    tile.appendChild(numLabel);

    tile.addEventListener('click', () => {
      if (selectedPhotoIndices.has(i)) {
        selectedPhotoIndices.delete(i);
        tile.classList.remove('selected');
      } else {
        selectedPhotoIndices.add(i);
        tile.classList.add('selected');
      }
      updateSelectedCount();
      hideLoginAlert();
    });

    photoGrid.appendChild(tile);
  }
}

function updateSelectedCount() {
  if (selectedCountBadge) {
    selectedCountBadge.textContent = `${selectedPhotoIndices.size} Selected`;
  }
}

/* ==============================================================================
   2. AUTHENTICATION & LOGIN LOGIC (EMAIL/MOBILE + PASSWORD + CAPTCHA)
   ============================================================================== */

function showLoginAlert(message, isSuccess = false) {
  loginAlertText.textContent = message;
  loginAlert.className = `alert-banner ${isSuccess ? 'success' : ''}`;
  loginAlert.classList.remove('hidden');
}

function hideLoginAlert() {
  loginAlert.classList.add('hidden');
}

// Toggle Show/Hide Password
togglePasswordBtn.addEventListener('click', () => {
  const isPass = passwordInput.type === 'password';
  passwordInput.type = isPass ? 'text' : 'password';
});

// Refresh Captcha
refreshCaptchaBtn.addEventListener('click', () => {
  renderPhotoCaptcha();
});

// Demo Auto-fill Helper
testFillBtn.addEventListener('click', (e) => {
  e.preventDefault();
  identifierInput.value = '4995251182';
  passwordInput.value = 'Admin@123';
  // auto select target tiles for convenience
  currentPhotoTiles.forEach((tile, idx) => {
    const el = photoGrid.children[idx];
    if (tile.isTarget) {
      selectedPhotoIndices.add(idx);
      el.classList.add('selected');
    } else {
      selectedPhotoIndices.delete(idx);
      el.classList.remove('selected');
    }
  });
  updateSelectedCount();
  hideLoginAlert();
});

// Form Submission & 3-Step Verification Gate
loginForm.addEventListener('submit', (e) => {
  e.preventDefault();
  hideLoginAlert();

  const identifier = identifierInput.value.trim();
  const password = passwordInput.value.trim();

  // 1. Validate Identifier (Email or Mobile or User ID)
  const isEmail = /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(identifier);
  const isMobileOrUserId = /^[0-9]{8,15}$/.test(identifier);

  if (!identifier) {
    showLoginAlert('Please enter your Email or Mobile Number.');
    identifierInput.focus();
    return;
  }

  if (!isEmail && !isMobileOrUserId) {
    showLoginAlert('Enter a valid Email address or 10-digit mobile number / User ID.');
    identifierInput.focus();
    return;
  }

  // 2. Validate Password
  if (!password) {
    showLoginAlert('Please enter your password.');
    passwordInput.focus();
    return;
  }

  if (password.length < 5) {
    showLoginAlert('Password must be at least 5 characters.');
    passwordInput.focus();
    return;
  }

  // 3. Validate 9-Photo Captcha
  const targetIndices = currentPhotoTiles.filter(t => t.isTarget).map(t => t.index);
  const isCorrect = selectedPhotoIndices.size === targetIndices.length &&
    targetIndices.every(idx => selectedPhotoIndices.has(idx));

  if (!isCorrect) {
    showLoginAlert(`Verification failed! Select all the photos with ${targetCategory}.`);
    renderPhotoCaptcha();
    return;
  }

  // ALL 3 CHECKS PASSED: Proceed to Home Page!
  showLoginAlert('Verification successful! Loading dashboard...', true);
  
  // Set Active User Info
  activeUser.user_id = identifier;
  activeUser.user_main_id = identifier;

  setTimeout(() => {
    transitionToHome();
  }, 500);
});

function transitionToHome() {
  loginView.classList.remove('active-view');
  loginView.classList.add('hidden-view');
  
  homeView.classList.remove('hidden-view');
  homeView.classList.add('active-view');

  // Update Header User Details
  document.getElementById('displayUserId').textContent = `ID: ${activeUser.user_id}`;
  document.getElementById('displayUserName').textContent = identifierInput.value.includes('@')
    ? identifierInput.value.split('@')[0].toUpperCase()
    : `Production User (${activeUser.user_id})`;
  document.getElementById('userInitial').textContent = activeUser.user_id.charAt(0).toUpperCase();

  // Load User Location Hierarchy from API
  loadUserLocations();
}

// Logout Handler
logoutBtn.addEventListener('click', () => {
  homeView.classList.remove('active-view');
  homeView.classList.add('hidden-view');

  loginView.classList.remove('hidden-view');
  loginView.classList.add('active-view');

  renderCaptcha();
  hideLoginAlert();
});

/* ==============================================================================
   3. HOME PAGE: FETCH & DISPLAY USER LOCATIONS (PRIMARY + ADDITIONAL)
   ============================================================================== */

async function loadUserLocations() {
  try {
    additionalLocationsContainer.innerHTML = `
      <div class="loading-state">
        <span class="spinner"></span> Querying authorized locations from server...
      </div>
    `;

    const res = await fetch(`${API_BASE_URL}/api/location/user/${encodeURIComponent(activeUser.user_id)}`);
    const data = await res.json();

    if (!data.success) {
      throw new Error(data.message || 'Failed to fetch location profile');
    }

    // 1. Render Primary Location Card
    const prim = data.primary_location;
    if (prim) {
      primNameEl.textContent = prim.name;
      primCodeEl.textContent = prim.code || 'HQ-MAIN';
      primCoordsEl.textContent = `${prim.latitude.toFixed(4)}° N, ${prim.longitude.toFixed(4)}° E`;
      primRadiusEl.textContent = `${prim.radius_meters} meters radius`;

      // Set live test coords to primary coords
      activeUser.latitude = prim.latitude;
      activeUser.longitude = prim.longitude;
      updateLiveCoordsDisplay();
    } else {
      primNameEl.textContent = 'No Primary Location Configured';
      primCoordsEl.textContent = '--';
      primRadiusEl.textContent = '--';
    }

    // 2. Render Additional Locations
    const additionals = data.additional_locations || [];
    additionalCountBadge.textContent = `${additionals.length} Locations`;

    if (additionals.length === 0) {
      additionalLocationsContainer.innerHTML = `
        <div class="loading-state" style="color: #94a3b8;">
          No additional locations registered yet. Add one using the form on the right!
        </div>
      `;
    } else {
      additionalLocationsContainer.innerHTML = additionals
        .map(
          (loc) => `
        <div class="additional-loc-card">
          <div>
            <div class="add-card-header">
              <span class="location-code-pill">${escapeHtml(loc.code || `LOC-${loc.id}`)}</span>
              <span style="font-size: 11px; color: #00f0ff;">ID #${loc.id}</span>
            </div>
            <h5 class="add-loc-name">${escapeHtml(loc.name)}</h5>
            <div class="add-loc-details">
              <span>📍 ${loc.latitude.toFixed(4)}°, ${loc.longitude.toFixed(4)}°</span>
              <span>🛡️ Radius: ${loc.radius_meters}m</span>
            </div>
          </div>
          <div class="add-card-actions">
            <button class="btn-set-primary-sm" onclick="handleSetPrimary(${loc.id}, '${escapeHtml(loc.name)}')">
              ★ Set as Primary
            </button>
            <button class="btn-delete-sm" onclick="handleDeleteLocation(${loc.id})">
              🗑️
            </button>
          </div>
        </div>
      `
        )
        .join('');
    }

    // 3. Populate Quick Switch Dropdown
    populateSwitchDropdown(prim, additionals);

  } catch (err) {
    additionalLocationsContainer.innerHTML = `
      <div class="loading-state" style="color: #ff3366;">
        ⚠️ Error connecting to API: ${escapeHtml(err.message)}
      </div>
    `;
  }
}

function populateSwitchDropdown(primary, additionals) {
  switchLocSelect.innerHTML = '<option value="">Select location to make primary...</option>';
  
  if (primary) {
    const opt = document.createElement('option');
    opt.value = primary.id;
    opt.textContent = `★ ${primary.name} (Current Primary)`;
    opt.disabled = true;
    switchLocSelect.appendChild(opt);
  }

  for (const loc of additionals) {
    const opt = document.createElement('option');
    opt.value = loc.id;
    opt.textContent = `${loc.name} (ID: ${loc.id})`;
    switchLocSelect.appendChild(opt);
  }
}

/* ==============================================================================
   4. SET PRIMARY LOCATION (API CALL)
   ============================================================================== */

window.handleSetPrimary = async function(locationId, locationName) {
  try {
    const res = await fetch(`${API_BASE_URL}/api/location/user/set-primary`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        user_main_id: activeUser.user_id,
        location_id: locationId,
      }),
    });

    const data = await res.json();
    if (data.success) {
      alert(`Success: "${locationName}" is now the Primary Location!`);
      loadUserLocations();
    } else {
      alert('Error setting primary location: ' + data.message);
    }
  } catch (err) {
    alert('Network error: ' + err.message);
  }
};

btnApplyPrimary.addEventListener('click', () => {
  const selectedId = switchLocSelect.value;
  if (!selectedId) {
    alert('Please select a location from the dropdown first.');
    return;
  }
  const selectedText = switchLocSelect.options[switchLocSelect.selectedIndex].text;
  window.handleSetPrimary(selectedId, selectedText);
});

/* ==============================================================================
   5. ADD NEW LOCATION (API CALL)
   ============================================================================== */

addLocationForm.addEventListener('submit', async (e) => {
  e.preventDefault();
  const name = document.getElementById('newLocName').value.trim();
  const latitude = parseFloat(document.getElementById('newLocLat').value);
  const longitude = parseFloat(document.getElementById('newLocLon').value);
  const radius_meters = parseFloat(document.getElementById('newLocRadius').value);
  const is_primary = document.getElementById('makePrimaryCheck').checked;

  try {
    const res = await fetch(`${API_BASE_URL}/api/location/user/add-location`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        user_main_id: activeUser.user_id,
        name,
        latitude,
        longitude,
        radius_meters,
        is_primary,
      }),
    });

    const data = await res.json();
    if (data.success) {
      alert(`Success: Location "${name}" added to authorized geofences!`);
      document.getElementById('newLocName').value = '';
      loadUserLocations();
    } else {
      alert('Failed to add location: ' + data.message);
    }
  } catch (err) {
    alert('Network error adding location: ' + err.message);
  }
});

/* ==============================================================================
   6. DELETE LOCATION (API CALL)
   ============================================================================== */

window.handleDeleteLocation = async function(id) {
  if (!confirm(`Are you sure you want to delete Location ID ${id}?`)) {
    return;
  }

  try {
    const res = await fetch(`${API_BASE_URL}/api/location/zones/${id}`, {
      method: 'DELETE',
    });
    const data = await res.json();
    if (data.success) {
      alert(`Location ID ${id} deleted successfully!`);
      loadUserLocations();
    } else {
      alert('Error: ' + data.message);
    }
  } catch (err) {
    alert('Network error: ' + err.message);
  }
};

/* ==============================================================================
   7. LIVE GPS ACQUISITION & GEOFENCE VERIFICATION
   ============================================================================== */

function updateLiveCoordsDisplay() {
  liveLatEl.textContent = activeUser.latitude.toFixed(4);
  liveLonEl.textContent = activeUser.longitude.toFixed(4);
  liveAccEl.textContent = `±${activeUser.accuracy.toFixed(1)}m`;
  liveDeviceEl.textContent = activeUser.mobile_id;
}

// Get Real GPS from Browser API
btnAcquireGps.addEventListener('click', () => {
  if (!navigator.geolocation) {
    alert('Geolocation is not supported by your browser.');
    return;
  }

  btnAcquireGps.innerHTML = '<span>📡 Acquiring GPS Satellite...</span>';

  navigator.geolocation.getCurrentPosition(
    (position) => {
      activeUser.latitude = position.coords.latitude;
      activeUser.longitude = position.coords.longitude;
      activeUser.accuracy = position.coords.accuracy || 10.0;
      updateLiveCoordsDisplay();
      btnAcquireGps.innerHTML = `
        <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
          <circle cx="12" cy="12" r="10"></circle>
          <polygon points="16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88 16.24 7.76"></polygon>
        </svg>
        <span>Real GPS Acquired ✓</span>
      `;
    },
    (err) => {
      alert('Could not acquire GPS: ' + err.message + '. Using base coordinates.');
      btnAcquireGps.innerHTML = '<span>Get Real Device GPS</span>';
    },
    { enableHighAccuracy: true, timeout: 8000 }
  );
});

// Verify Location Access Button (POST /api/location/verify)
btnVerifyLocation.addEventListener('click', async () => {
  btnVerifyLocation.innerHTML = '<span class="spinner"></span> <span>Verifying Geofence Access...</span>';
  btnVerifyLocation.disabled = true;

  try {
    const payload = {
      user_main_id: activeUser.user_id,
      mobile_id: activeUser.mobile_id,
      app_id: activeUser.app_id,
      latitude: activeUser.latitude,
      longitude: activeUser.longitude,
      accuracy: activeUser.accuracy,
      timestamp: new Date().toISOString(),
    };

    const res = await fetch(`${API_BASE_URL}/api/location/verify`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });

    const data = await res.json();
    verifyResultCard.classList.remove('hidden');

    if (data.success && data.access_granted) {
      verifyResultCard.className = 'verify-result-banner glass-panel success';
      resultStatusIcon.className = 'result-icon-circle success';
      resultStatusIcon.textContent = '✓';
      resultTitle.textContent = 'ACCESS GRANTED';
      resultTitle.style.color = '#00e676';
      resultMessage.textContent = data.message;
      resDistanceBadge.textContent = `Distance: ${data.distance}m`;
      resValidityBadge.textContent = data.validity || 'Valid for 60 mins';
      resAuditBadge.textContent = `Audit ID: #${data.audit_id || '99'}`;
    } else {
      verifyResultCard.className = 'verify-result-banner glass-panel failed';
      resultStatusIcon.className = 'result-icon-circle failed';
      resultStatusIcon.textContent = '✕';
      resultTitle.textContent = 'ACCESS DENIED';
      resultTitle.style.color = '#ff3366';
      resultMessage.textContent = data.message || 'Device coordinates are outside any authorized perimeter.';
      resDistanceBadge.textContent = `Distance: ${data.distance || 'Out of bounds'}m`;
      resValidityBadge.textContent = data.error_code || 'OUT_OF_GEOFENCE';
      resAuditBadge.textContent = `Audit ID: #${data.audit_id || '0'}`;
    }
  } catch (err) {
    verifyResultCard.classList.remove('hidden');
    verifyResultCard.className = 'verify-result-banner glass-panel failed';
    resultTitle.textContent = 'CONNECTION ERROR';
    resultMessage.textContent = 'Could not reach verification gateway: ' + err.message;
  } finally {
    btnVerifyLocation.innerHTML = `
      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
        <path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/>
        <path d="M9 12l2 2 4-4"/>
      </svg>
      <span>Verify Location Access Now</span>
    `;
    btnVerifyLocation.disabled = false;
  }
});

// Helper: Escape HTML
function escapeHtml(str) {
  if (!str) return '';
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

// Initial Boot
document.addEventListener('DOMContentLoaded', () => {
  renderPhotoCaptcha();
  updateLiveCoordsDisplay();
});
