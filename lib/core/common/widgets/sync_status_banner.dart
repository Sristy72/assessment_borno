import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../sync/sync_engine.dart';
import '../../theme/app_colors.dart';
import '../../../features/courses/screens/sync_center_screen.dart';

class SyncStatusBanner extends StatelessWidget {
  const SyncStatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncEngine>();

    return Obx(() {
      final online = sync.isOnline.value;
      final syncing = sync.isSyncing.value;
      final pending = sync.pendingCount.value;
      final conflicts = sync.conflictCount.value;
      final rejected = sync.rejectedCount.value;

      Color bgColor;
      Color fgColor;
      IconData icon;
      String label;

      if (conflicts > 0 || rejected > 0) {
        bgColor = AppColors.red.withValues(alpha: 0.12);
        fgColor = AppColors.red;
        icon = Icons.warning_amber_rounded;
        label = '$conflicts conflict(s), $rejected rejected — Tap to resolve';
      } else if (!online) {
        bgColor = AppColors.warningAmber.withValues(alpha: 0.14);
        fgColor = const Color(0xFF92400E);
        icon = Icons.cloud_off_rounded;
        label = pending > 0
            ? 'Offline Mode • $pending change(s) queued locally'
            : 'Offline Mode • Cached courses & notes available';
      } else if (syncing) {
        bgColor = AppColors.primaryButtonBright.withValues(alpha: 0.1);
        fgColor = AppColors.primaryButtonDeep;
        icon = Icons.sync_rounded;
        label = 'Syncing offline changes...';
      } else if (pending > 0) {
        bgColor = AppColors.warningAmber.withValues(alpha: 0.12);
        fgColor = const Color(0xFF92400E);
        icon = Icons.upload_rounded;
        label = '$pending local change(s) waiting to sync';
      } else {
        bgColor = AppColors.successGreen.withValues(alpha: 0.1);
        fgColor = AppColors.successGreen;
        icon = Icons.cloud_done_rounded;
        final syncedAt = sync.lastSyncedAt.value;
        final timeStr = syncedAt == null
            ? 'Ready'
            : '${syncedAt.toLocal().hour.toString().padLeft(2, '0')}:${syncedAt.toLocal().minute.toString().padLeft(2, '0')}';
        label = 'Online • Synced ($timeStr)';
      }

      return Material(
        color: bgColor,
        child: InkWell(
          onTap: () => Get.to(() => const SyncCenterScreen()),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                if (syncing)
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fgColor,
                    ),
                  )
                else
                  Icon(icon, size: 17, color: fgColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  'Sync Center',
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: fgColor),
              ],
            ),
          ),
        ),
      );
    });
  }
}
