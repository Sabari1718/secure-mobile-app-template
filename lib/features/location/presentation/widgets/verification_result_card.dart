import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/location_verification_response.dart';

/// Card showing the verification result evaluated by the backend Security Gateway
class VerificationResultCard extends StatelessWidget {
  final LocationVerificationResponse? response;
  final bool isVerifying;
  final String? errorMessage;
  final VoidCallback onRetry;

  const VerificationResultCard({
    super.key,
    required this.response,
    required this.isVerifying,
    required this.errorMessage,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _getBorderColor(),
          width: 1.2,
        ),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.cloud_sync_rounded,
                    color: AppColors.primaryLight,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'API Security Gateway Verification',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (isVerifying)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(AppColors.primaryLight),
                  ),
                )
              else if (response != null)
                _buildVerificationBadge(),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: AppColors.border, height: 1),
          const SizedBox(height: 16),

          if (isVerifying) ...[
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    CircularProgressIndicator(
                      valueColor:
                          AlwaysStoppedAnimation<Color>(AppColors.primaryLight),
                    ),
                    SizedBox(height: 14),
                    Text(
                      'Submitting payload to central API...',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Verifying coordinates against geofence rules',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else if (errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.errorContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: AppColors.errorBorder.withValues(alpha: 0.6)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.error,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Verification Error',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          errorMessage!,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Retry Verification'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primaryLight,
                ),
              ),
            ),
          ] else if (response == null) ...[
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Awaiting GPS fix to initiate verification handshake.',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ] else ...[
            // Status Banner
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: response!.accessGranted
                    ? AppColors.successContainer.withValues(alpha: 0.4)
                    : AppColors.errorContainer.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: response!.accessGranted
                      ? AppColors.successBorder
                      : AppColors.errorBorder,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    response!.accessGranted
                        ? Icons.check_circle_rounded
                        : Icons.cancel_rounded,
                    color: response!.accessGranted
                        ? AppColors.success
                        : AppColors.error,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          response!.accessGranted
                              ? 'Access Authorization Granted'
                              : 'Access Denied / Verification Failed',
                          style: TextStyle(
                            color: response!.accessGranted
                                ? AppColors.success
                                : AppColors.error,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          response!.message,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Details Grid
            Row(
              children: [
                Expanded(
                  child: _buildDetailTile(
                    label: 'Location Name',
                    value: response!.locationName ?? 'N/A',
                    icon: Icons.store_mall_directory_rounded,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildDetailTile(
                    label: 'Perimeter Distance',
                    value: response!.distance != null
                        ? '${response!.distance!.toStringAsFixed(1)} m'
                        : 'Exact',
                    icon: Icons.social_distance_rounded,
                  ),
                ),
              ],
            ),

            if (response!.validity != null || response!.validUntil != null) ...[
              const SizedBox(height: 12),
              _buildDetailTile(
                label: 'Verification Validity',
                value: response!.validity ??
                    response!.validUntil?.toLocal().toString() ??
                    'Valid for current session',
                icon: Icons.timer_outlined,
              ),
            ],
          ],
        ],
      ),
    );
  }

  Color _getBorderColor() {
    if (errorMessage != null) return AppColors.errorBorder.withValues(alpha: 0.6);
    if (response == null) return AppColors.border;
    return response!.accessGranted
        ? AppColors.successBorder.withValues(alpha: 0.7)
        : AppColors.errorBorder.withValues(alpha: 0.7);
  }

  Widget _buildVerificationBadge() {
    final verified = response!.locationVerified;
    final granted = response!.accessGranted;

    final color = (verified && granted)
        ? AppColors.success
        : (verified ? AppColors.warning : AppColors.error);
    final bgColor = (verified && granted)
        ? AppColors.successContainer
        : (verified ? AppColors.warningContainer : AppColors.errorContainer);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        granted ? 'VERIFIED' : 'FAILED',
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildDetailTile({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.textSecondary, size: 14),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
