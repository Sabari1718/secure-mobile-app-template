import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/location_repository.dart';
import '../providers/location_state.dart';

/// Card displaying the current hardware GPS state and OS permission status
class LocationStatusCard extends StatelessWidget {
  final LocationState state;

  const LocationStatusCard({
    super.key,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.security,
                  color: AppColors.primaryLight,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Security Compliance',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Mandatory device geo-verification',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(color: AppColors.border, height: 1),
          const SizedBox(height: 18),

          // GPS Hardware Status Row
          _buildStatusRow(
            title: 'GPS Hardware / Location Services',
            subtitle: state.isGpsChecking
                ? 'Verifying service availability...'
                : (state.isGpsEnabled ? 'Enabled & Active' : 'Disabled on device'),
            statusBadge: _buildGpsBadge(state),
            icon: Icons.satellite_alt_rounded,
          ),

          const SizedBox(height: 14),

          // OS Permission Status Row
          _buildStatusRow(
            title: 'Operating System Permission',
            subtitle: _getPermissionSubtitle(state.permissionStatus),
            statusBadge: _buildPermissionBadge(state.permissionStatus),
            icon: Icons.verified_user_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusRow({
    required String title,
    required String subtitle,
    required Widget statusBadge,
    required IconData icon,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, color: AppColors.textSecondary, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        statusBadge,
      ],
    );
  }

  Widget _buildGpsBadge(LocationState state) {
    if (state.isGpsChecking) {
      return _badge(
        text: 'Checking',
        color: AppColors.info,
        bgColor: AppColors.infoContainer,
      );
    }

    if (state.isGpsEnabled) {
      return _badge(
        text: 'Active',
        color: AppColors.success,
        bgColor: AppColors.successContainer,
      );
    }

    return _badge(
      text: 'Disabled',
      color: AppColors.error,
      bgColor: AppColors.errorContainer,
    );
  }

  Widget _buildPermissionBadge(LocationPermissionStatus status) {
    switch (status) {
      case LocationPermissionStatus.granted:
        return _badge(
          text: 'Granted',
          color: AppColors.success,
          bgColor: AppColors.successContainer,
        );
      case LocationPermissionStatus.denied:
        return _badge(
          text: 'Denied',
          color: AppColors.warning,
          bgColor: AppColors.warningContainer,
        );
      case LocationPermissionStatus.permanentlyDenied:
        return _badge(
          text: 'Blocked',
          color: AppColors.error,
          bgColor: AppColors.errorContainer,
        );
      case LocationPermissionStatus.serviceDisabled:
        return _badge(
          text: 'Unavailable',
          color: AppColors.error,
          bgColor: AppColors.errorContainer,
        );
      case LocationPermissionStatus.notDetermined:
        return _badge(
          text: 'Not Requested',
          color: AppColors.textSecondary,
          bgColor: AppColors.surfaceElevated,
        );
    }
  }

  String _getPermissionSubtitle(LocationPermissionStatus status) {
    switch (status) {
      case LocationPermissionStatus.granted:
        return 'Precision access granted';
      case LocationPermissionStatus.denied:
        return 'Permission denied by user';
      case LocationPermissionStatus.permanentlyDenied:
        return 'Permanently blocked in settings';
      case LocationPermissionStatus.serviceDisabled:
        return 'Hardware service unavailable';
      case LocationPermissionStatus.notDetermined:
        return 'Awaiting permission prompt';
    }
  }

  Widget _badge({
    required String text,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.6), width: 1),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
