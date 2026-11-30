import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../services/core/api_client.dart';
import '../../providers/core/session_actions.dart';
import '../../providers/employee/employee_providers.dart';
import '../../services/services.dart';
import '../../widgets/widgets.dart';
import '../../models/models.dart';

/// The 3 info sections under Profile, shown in a bottom sheet.
enum ProfileSection {
  employee('Employee Details', Icons.person_outline_rounded),
  company('Company Information', Icons.business_outlined),
  contact('Contact Information', Icons.contact_phone_outlined);

  const ProfileSection(this.title, this.icon);
  final String title;
  final IconData icon;

  /// Rows shown on the info page.
  Map<String, String> rowsFor(Employee e) => switch (this) {
    ProfileSection.employee => {
      'Full name': e.name,
      'Employee ID': e.id,
      'Designation': e.designation,
      'Department': e.department,
    },
    ProfileSection.company => {
      'Company': e.company,
      'Reporting manager': e.reportingManager,
      'Work location': e.workLocation,
    },
    ProfileSection.contact => {
      'Email': e.email ?? 'Not provided',
      'Phone': e.phone ?? 'Not provided',
      'Emergency contact': e.emergencyContact ?? 'Not provided',
    },
  };
}

/// Avatar, name, info links, attendance log, log out (HTML: pages.profile).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _logOut(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirm(context, 'Log out', 'Do you want to log out?');
    if (!ok || !context.mounted) return;
    try {
      await SessionActions(ref).logOut(); // revokes the OAuth tokens
    } on ApiException catch (e) {
      // The phone is logged out anyway; the server token expires on its own.
      debugPrint('Logout: server not reached: $e');
    }
    if (context.mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(currentEmployeeProvider);

    return SubPageScaffold(
      title: 'Profile',
      body: Column(
        children: [
          Expanded(
            child: AsyncBody(
              value: async,
              onRetry: () => ref.invalidate(currentEmployeeProvider),
              builder: (me) => ListView(
                padding: const EdgeInsets.all(10),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        // Photo comes from the backend; view-only here.
                        EmployeeAvatar(employee: me, radius: 42),
                        const SizedBox(height: 8),
                        Text(
                          me.name,
                          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${me.designation.toUpperCase()} · ${me.id}',
                          style: const TextStyle(fontSize: 12, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final section in ProfileSection.values)
                          _LinkRow(
                            icon: section.icon,
                            label: section.title,
                            onTap: () => showProfileInfo(context, section),
                          ),
                        _LinkRow(
                          icon: Icons.event_available_outlined,
                          label: 'Attendance log',
                          showDivider: false,
                          onTap: () => context.push('/attendance'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SecondaryButton(label: 'Log Out', onPressed: () => _logOut(context, ref)),
                ],
              ),
            ),
          ),
          // Profile not loaded (server unreachable): still allow logging out.
          if (async.hasError && !async.hasValue)
            Padding(
              padding: const EdgeInsets.all(10),
              child: SecondaryButton(label: 'Log Out', onPressed: () => _logOut(context, ref)),
            ),
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool showDivider;

  const _LinkRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(bottom: BorderSide(color: AppColors.line))
              : null,
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: AppColors.mid),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
            const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet with one section's key/value rows. Same look as the
/// request details sheet (white, rounded top, title + close button).
Future<void> showProfileInfo(BuildContext context, ProfileSection section) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true, // allow taller than half screen
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => _ProfileInfoSheet(section: section),
  );
}

class _ProfileInfoSheet extends ConsumerWidget {
  final ProfileSection section;

  const _ProfileInfoSheet({required this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(currentEmployeeProvider);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      section.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
              AsyncBody(
                value: async,
                onRetry: () => ref.invalidate(currentEmployeeProvider),
                builder: (me) {
                  final rows = section.rowsFor(me).entries.toList();
                  return Column(
                    children: [
                      for (final (i, row) in rows.indexed)
                        KeyValueRow(
                          label: row.key,
                          text: row.value.isEmpty ? '—' : row.value,
                          showDivider: i < rows.length - 1,
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
