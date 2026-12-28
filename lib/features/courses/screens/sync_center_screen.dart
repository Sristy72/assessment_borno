import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/network/lms_websocket_client.dart';
import '../../../core/storage/local_database.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/sync/sync_models.dart';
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
        final outbox = sync.outboxItems;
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
                        _StatChip('Courses', stats['courses'] ?? 0),
                        _StatChip('Lessons', stats['lessons'] ?? 0),
                        _StatChip('Enrollments', stats['enrollments'] ?? 0),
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
            const SizedBox(height: 16),
            Text(
              'Outbox Mutation Queue (${outbox.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (outbox.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,
                        color: AppColors.successGreen,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'All local changes are synced with the server.',
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...outbox.map(
                (m) => _OutboxItemCard(mutation: m, sync: sync),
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

class _OutboxItemCard extends StatelessWidget {
  final OutboxMutation mutation;
  final SyncEngine sync;

  const _OutboxItemCard({required this.mutation, required this.sync});

  @override
  Widget build(BuildContext context) {
    final isConflict = mutation.status == 'conflict';
    final isRejected = mutation.status == 'rejected';
    final color = isConflict
        ? AppColors.warningAmber
        : isRejected
            ? AppColors.red
            : AppColors.primaryButtonBright;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    mutation.status.toUpperCase(),
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    mutation.type,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Payload: ${mutation.data}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            if (mutation.errorMessage != null) ...[
              const SizedBox(height: 6),
              Text(
                '${mutation.errorCode ?? 'ERROR'}: ${mutation.errorMessage}',
                style: TextStyle(fontSize: 12, color: color),
              ),
            ],
            if (isConflict && mutation.conflictRecord != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Server version (rev ${mutation.conflictRecord!['rev']}): ${mutation.conflictRecord!['body'] ?? mutation.conflictRecord}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () =>
                          sync.resolveConflictKeepServer(mutation),
                      child: const Text('Keep Server'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => sync.resolveConflictUseLocal(mutation),
                      child: const Text('Use Mine'),
                    ),
                  ),
                ],
              ),
            ] else if (isRejected) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton(
                    onPressed: () => sync.retryRejected(mutation),
                    child: const Text('Retry'),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => sync.dismissMutation(mutation.mutationId),
                    child: const Text('Dismiss'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
