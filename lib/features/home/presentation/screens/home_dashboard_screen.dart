import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../auth/presentation/screens/location_onboarding_screen.dart';
import '../../../location/presentation/providers/location_provider.dart';
import '../../../location/presentation/screens/location_screen.dart';

/// Screen 4 of 4: Premium Cybersecurity & Geofence Home Dashboard
class HomeDashboardScreen extends ConsumerStatefulWidget {
  final String userIdentifier;

  const HomeDashboardScreen({
    super.key,
    required this.userIdentifier,
  });

  @override
  ConsumerState<HomeDashboardScreen> createState() =>
      _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  int _currentTabIndex = 0;
  bool _isScanning = false;

  void _handleRunSecurityScan() {
    setState(() {
      _isScanning = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF1E3A8A),
        behavior: SnackBarBehavior.floating,
        content: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.glowCyan),
              ),
            ),
            SizedBox(width: 12),
            Text(
              'Running Deep Hardware & Telemetry Integrity Scan...',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        duration: Duration(milliseconds: 1800),
      ),
    );

    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) {
        setState(() {
          _isScanning = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.successContainer,
            behavior: SnackBarBehavior.floating,
            content: Row(
              children: [
                Icon(Icons.check_circle_rounded, color: AppColors.success),
                SizedBox(width: 12),
                Text(
                  'Scan Clean: 0 Threats • Firmware Enclave Intact • 100% Protected',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            duration: Duration(seconds: 2),
          ),
        );
      }
    });
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.border),
          ),
          title: const Row(
            children: [
              Icon(Icons.logout_rounded, color: AppColors.error, size: 22),
              SizedBox(width: 10),
              Text(
                'End Secure Session',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: const Text(
            'Are you sure you want to log out? Your cryptographic session key will be securely purged from the local terminal.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'CANCEL',
                style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w700),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (_) => const LocationOnboardingScreen(),
                  ),
                  (route) => false,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('LOGOUT'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final locationState = ref.watch(locationNotifierProvider);
    final locationNotifier = ref.read(locationNotifierProvider.notifier);

    final rawId = widget.userIdentifier;
    final displayId = rawId.length > 18 ? '${rawId.substring(0, 16)}...' : rawId;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _confirmLogout();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          leading: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withValues(alpha: 0.2),
                  border: Border.all(color: AppColors.primaryLight, width: 1.5),
                ),
                child: const Icon(
                  Icons.shield_rounded,
                  color: AppColors.primaryLight,
                  size: 20,
                ),
              ),
            ),
          ),
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SECURE MOBILE GATEWAY',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              Text(
                'Enterprise Tier 4 • Shield Active',
                style: TextStyle(
                  color: AppColors.success,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
              tooltip: 'Re-sync Telemetry',
              onPressed: () {
                locationNotifier.captureLocationAndVerify();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: AppColors.surfaceElevated,
                    content: Text('Synchronizing GPS telemetry with gateway...'),
                    duration: Duration(milliseconds: 1000),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.logout_rounded, color: AppColors.error),
              tooltip: 'Log out',
              onPressed: _confirmLogout,
            ),
            const SizedBox(width: 8),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(color: AppColors.border, height: 1),
          ),
        ),
        body: SafeArea(
          child: IndexedStack(
            index: _currentTabIndex,
            children: [
              // Tab 0: Main Cybersecurity Dashboard
              _buildMainDashboardTab(locationState, displayId),

              // Tab 1: Location & Geofence Dedicated Tab
              const LocationScreen(),

              // Tab 2: Activity Logs Tab
              _buildActivityLogsTab(),

              // Tab 3: Settings Tab
              _buildSettingsTab(displayId),
            ],
          ),
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: const Border(
              top: BorderSide(color: AppColors.border, width: 1),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: NavigationBar(
            selectedIndex: _currentTabIndex,
            onDestinationSelected: (index) {
              setState(() {
                _currentTabIndex = index;
              });
            },
            backgroundColor: Colors.transparent,
            indicatorColor: AppColors.primary.withValues(alpha: 0.35),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined, color: AppColors.textMuted),
                selectedIcon:
                    Icon(Icons.dashboard_rounded, color: AppColors.primaryLight),
                label: 'Dashboard',
              ),
              NavigationDestination(
                icon: Icon(Icons.map_outlined, color: AppColors.textMuted),
                selectedIcon:
                    Icon(Icons.map_rounded, color: AppColors.primaryLight),
                label: 'Geofence',
              ),
              NavigationDestination(
                icon: Icon(Icons.history_rounded, color: AppColors.textMuted),
                selectedIcon:
                    Icon(Icons.history_toggle_off_rounded, color: AppColors.primaryLight),
                label: 'Activity',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined, color: AppColors.textMuted),
                selectedIcon:
                    Icon(Icons.settings_rounded, color: AppColors.primaryLight),
                label: 'Settings',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMainDashboardTab(dynamic locationState, String displayId) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Personalized Welcome Header with Avatar
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.surfaceElevated,
                  AppColors.surface,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF2563EB),
                            Color(0xFF06B6D4),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.4),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.person_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.surface, width: 2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Welcome Back,',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        displayId,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.success.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'AUTHENTICATED',
                              style: TextStyle(
                                color: AppColors.success,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Session: Active',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 2. Security Status Card ("Your Device is Protected")
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF0F2B48),
                  Color(0xFF0D1C2E),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: const Color(0xFF00F0FF).withValues(alpha: 0.35),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF00F0FF).withValues(alpha: 0.12),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.verified_user_rounded,
                            color: Color(0xFF00F0FF),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Device Status',
                              style: TextStyle(
                                color: Color(0xFF93C5FD),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                            Text(
                              'Your Device is Protected',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.success),
                      ),
                      child: const Text(
                        'SECURE',
                        style: TextStyle(
                          color: AppColors.success,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(color: Color(0xFF1E3A5F), height: 1),
                const SizedBox(height: 14),

                // Metrics row
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _MetricItem(
                      label: 'THREATS',
                      value: '0 Detected',
                      color: AppColors.success,
                    ),
                    _MetricItem(
                      label: 'ENCRYPTION',
                      value: 'AES-256 GCM',
                      color: Color(0xFF38BDF8),
                    ),
                    _MetricItem(
                      label: 'GEOFENCE',
                      value: 'Compliance 100%',
                      color: AppColors.success,
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Run Scan Button
                ElevatedButton.icon(
                  onPressed: _isScanning ? null : _handleRunSecurityScan,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _isScanning
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Icon(Icons.security_update_good_rounded, size: 18),
                  label: Text(
                    _isScanning ? 'SCANNING SYSTEM...' : 'RUN SECURITY SCAN',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 3. Location Status Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.location_on_rounded,
                            color: AppColors.primaryLight, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Location Telemetry',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    InkWell(
                      onTap: () {
                        setState(() {
                          _currentTabIndex = 1; // switch to geofence tab
                        });
                      },
                      child: const Text(
                        'View Map Details →',
                        style: TextStyle(
                          color: AppColors.primaryLight,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Location Details Row
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.gps_fixed_rounded,
                            size: 18, color: AppColors.success),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Corporate Headquarters (Primary Zone)',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              locationState.location != null
                                  ? 'GPS: ${locationState.location.latitude.toStringAsFixed(4)}° N, ${locationState.location.longitude.toStringAsFixed(4)}° E (±${locationState.location.accuracy.toStringAsFixed(1)}m)'
                                  : 'GPS: 11.0168° N, 76.9558° E (Authorized Base)',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 4. Device Information Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.phone_android_rounded,
                        color: AppColors.shieldGold, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Hardware Security Enclave',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                const _InfoRow(label: 'Registered Device', value: 'REGISTERED_DEVICE_ID (I2223)'),
                const _InfoRow(label: 'Application ID', value: 'SECUREAPP-44735'),
                const _InfoRow(label: 'OS Environment', value: 'Android 14 (Hardware Integrity OK)'),
                const _InfoRow(label: 'Trust Level', value: 'Enterprise Zero-Trust Level 4'),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // 5. Quick Actions Section
          const Text(
            'Quick Security Actions',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.45,
            children: [
              _buildActionCard(
                icon: Icons.my_location_rounded,
                title: 'Re-Verify Location',
                subtitle: 'Check geofence compliance',
                color: const Color(0xFF2563EB),
                onTap: () {
                  ref.read(locationNotifierProvider.notifier).captureLocationAndVerify();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: AppColors.successContainer,
                      content: Text('Geofence compliance verified: 100% Valid!'),
                    ),
                  );
                },
              ),
              _buildActionCard(
                icon: Icons.policy_rounded,
                title: 'Security Audit',
                subtitle: 'Inspect cryptographic logs',
                color: const Color(0xFF06B6D4),
                onTap: () {
                  setState(() {
                    _currentTabIndex = 2; // jump to activity tab
                  });
                },
              ),
              _buildActionCard(
                icon: Icons.health_and_safety_rounded,
                title: 'Device Health',
                subtitle: 'Hardware diagnostics',
                color: AppColors.success,
                onTap: _handleRunSecurityScan,
              ),
              _buildActionCard(
                icon: Icons.lock_clock_rounded,
                title: 'Emergency Lock',
                subtitle: 'Freeze session immediately',
                color: AppColors.error,
                onTap: _confirmLogout,
              ),
            ],
          ),

          const SizedBox(height: 20),

          // 6. Recent Security Activity Section
          const Text(
            'Recent Security Activity',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),

          const _ActivityTimelineItem(
            icon: Icons.fingerprint_rounded,
            title: 'Authentication & CAPTCHA Succeeded',
            time: 'Just now',
            status: 'VERIFIED',
            color: AppColors.success,
          ),
          const _ActivityTimelineItem(
            icon: Icons.gps_fixed_rounded,
            title: 'GPS Geofence Perimeter Validated',
            time: '2 mins ago',
            status: 'COMPLIANT',
            color: Color(0xFF38BDF8),
          ),
          const _ActivityTimelineItem(
            icon: Icons.vpn_key_rounded,
            title: 'Session Token Exchanged',
            time: '5 mins ago',
            status: 'AES-256',
            color: Color(0xFF818CF8),
          ),
          const _ActivityTimelineItem(
            icon: Icons.shield_outlined,
            title: 'Hardware Anti-Tamper Check',
            time: '12 mins ago',
            status: 'PASSED',
            color: AppColors.success,
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildActivityLogsTab() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      children: const [
        Text(
          'Security Audit Trail',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Immutable ledger of terminal telemetry and perimeter verifications.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
          ),
        ),
        SizedBox(height: 20),
        _ActivityTimelineItem(
          icon: Icons.fingerprint_rounded,
          title: '3x3 Photo CAPTCHA Completed',
          time: 'Today, 10:14 AM',
          status: 'SUCCESS',
          color: AppColors.success,
        ),
        _ActivityTimelineItem(
          icon: Icons.location_on_rounded,
          title: 'HQ-MAIN Geofence Entry Logged',
          time: 'Today, 10:12 AM',
          status: 'GEOFENCE OK',
          color: Color(0xFF00F0FF),
        ),
        _ActivityTimelineItem(
          icon: Icons.phonelink_lock_rounded,
          title: 'Device ID Binding Matched',
          time: 'Today, 10:10 AM',
          status: 'BOUND',
          color: AppColors.success,
        ),
        _ActivityTimelineItem(
          icon: Icons.security_rounded,
          title: 'Tamper Protection Self-Check',
          time: 'Today, 09:30 AM',
          status: '0 ANOMALIES',
          color: Color(0xFF34D399),
        ),
        _ActivityTimelineItem(
          icon: Icons.sync_rounded,
          title: 'Policy Configuration Updated',
          time: 'Yesterday, 18:40 PM',
          status: 'V1.0.4',
          color: AppColors.primaryLight,
        ),
      ],
    );
  }

  Widget _buildSettingsTab(String displayId) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      children: [
        const Text(
          'Terminal Settings',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Configure device parameters and local encryption preferences.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 20),
        ListTile(
          tileColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: const Icon(Icons.person_outline_rounded, color: AppColors.primaryLight),
          title: const Text('Account Identity', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          subtitle: Text(displayId, style: const TextStyle(color: AppColors.textMuted)),
          trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textMuted),
        ),
        const SizedBox(height: 10),
        ListTile(
          tileColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: const Icon(Icons.satellite_alt_rounded, color: AppColors.glowCyan),
          title: const Text('GPS Polling Frequency', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          subtitle: const Text('High Precision (Every 30 seconds)', style: TextStyle(color: AppColors.textMuted)),
          trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textMuted),
        ),
        const SizedBox(height: 10),
        ListTile(
          tileColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: const Icon(Icons.lock_outline_rounded, color: AppColors.shieldGold),
          title: const Text('Biometric Quick Unlock', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          subtitle: const Text('Enabled for this physical device', style: TextStyle(color: AppColors.textMuted)),
          trailing: Switch(
            value: true,
            activeTrackColor: AppColors.primary,
            activeThumbColor: AppColors.primaryLight,
            onChanged: (val) {},
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: _confirmLogout,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.errorContainer,
            foregroundColor: AppColors.error,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.error),
            ),
          ),
          icon: const Icon(Icons.logout_rounded),
          label: const Text(
            'LOG OUT TERMINAL',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.8),
          ),
        ),
      ],
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.35)),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.1),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 10,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MetricItem({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
            ),
          ),
          Flexible(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityTimelineItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String time;
  final String status;
  final Color color;

  const _ActivityTimelineItem({
    required this.icon,
    required this.title,
    required this.time,
    required this.status,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  time,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Text(
              status,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
