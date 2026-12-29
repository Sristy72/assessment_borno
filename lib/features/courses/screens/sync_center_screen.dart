import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/network/lms_websocket_client.dart';
import '../../../core/storage/local_database.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/theme/app_colors.dart';

class SyncCenterScreen extends StatelessWidget {
  const SyncCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = Get.find<SyncEngine>();
    final ws = Get.find<LmsWebSocketClient>();
    final db = LocalDatabase.instance;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Offline Sync Center'),
        actions: [
          Obx(
            () => IconButton(
              tooltip: 'Sync Now',
              onPressed: sync.isSyncing.value ? null : () => sync.syncNow(),
              icon: sync.isSyncing.value
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded),
            ),
          ),
        ],
      ),
      body: Obx(() {
        final _ = sync.syncRevision.value;
        final stats = db.getStorageStats();
        final cursor = db.getSyncCursor();
        final wsState = ws.connectionState.value;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          sync.isOnline.value
                              ? Icons.wifi_rounded
                              : Icons.wifi_off_rounded,
                          color: sync.isOnline.value
                              ? AppColors.successGreen
                              : AppColors.warningAmber,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            sync.isOnline.value
                                ? 'Network Online'
                                : 'Offline Mode Active',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Chip(
                          label: Text('WS: ${wsState.name}'),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Last synced: ${sync.lastSyncedAt.value?.toLocal().toString().split('.').first ?? 'Never'}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Sync cursor: ${cursor != null && cursor.isNotEmpty ? '${cursor.substring(0, cursor.length > 22 ? 22 : cursor.length)}...' : 'Initial (not pulled yet)'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (sync.lastSyncError.value.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Last error: ${sync.lastSyncError.value}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.red,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed:
                            sync.isSyncing.value ? null : () => sync.syncNow(),
                        icon: const Icon(Icons.sync_rounded),
                        label: Text(
                          sync.isSyncing.value ? 'Syncing...' : 'Sync Now',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Offline Cache Snapshot (Hive)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _StatChip('Enrolled Courses', stats['courses'] ?? 0),
                        _StatChip('Enrolled Lessons', stats['lessons'] ?? 0),
                        // _StatChip('Enrollments', stats['enrollments'] ?? 0),
                        _StatChip('Progress', stats['progress'] ?? 0),
                        _StatChip('Notes', stats['notes'] ?? 0),
                        _StatChip('Bookmarks', stats['bookmarks'] ?? 0),
                        _StatChip(
                          'Chat Queue',
                          stats['pendingMessages'] ?? 0,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final int count;
  const _StatChip(this.label, this.count);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$label: $count',
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}
