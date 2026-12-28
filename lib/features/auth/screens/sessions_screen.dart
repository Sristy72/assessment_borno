import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../controller/auth_controller.dart';

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  final _authCtrl = Get.find<AuthController>();

  @override
  void initState() {
    super.initState();
    _authCtrl.fetchSessions();
  }

  String _fmtDate(DateTime dt) {
    final local = dt.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Active Devices'),
        actions: [
          IconButton(
            onPressed: () => _authCtrl.fetchSessions(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Obx(() {
        if (_authCtrl.isSessionsLoading.value && _authCtrl.sessions.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_authCtrl.sessions.isEmpty) {
          return const Center(
            child: Text('No active sessions found or currently offline.'),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _authCtrl.sessions.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final session = _authCtrl.sessions[index];
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: session.isCurrent
                      ? AppColors.successGreen.withValues(alpha: 0.14)
                      : AppColors.surfaceVariant,
                  child: Icon(
                    Icons.devices_rounded,
                    color: session.isCurrent
                        ? AppColors.successGreen
                        : AppColors.textSecondary,
                  ),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        session.deviceName ?? 'Unknown Device',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (session.isCurrent)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.successGreen.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'This device',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.successGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                subtitle: Text(
                  'Last used: ${_fmtDate(session.lastUsedAt)}\nExpires: ${_fmtDate(session.expiresAt)}',
                  style: const TextStyle(fontSize: 12),
                ),
                isThreeLine: true,
                trailing: session.isCurrent
                    ? null
                    : IconButton(
                        tooltip: 'Log out device',
                        icon: const Icon(
                          Icons.logout_rounded,
                          color: AppColors.red,
                        ),
                        onPressed: () async {
                          await _authCtrl.revokeSession(session.id);
                        },
                      ),
              ),
            );
          },
        );
      }),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: OutlinedButton.icon(
            onPressed: () => _authCtrl.logout(allDevices: true),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.red,
              side: const BorderSide(color: AppColors.red),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: const Icon(Icons.phonelink_erase_rounded),
            label: const Text('Log out of all devices'),
          ),
        ),
      ),
    );
  }
}
