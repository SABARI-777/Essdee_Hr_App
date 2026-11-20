import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/employee.dart';
import '../../providers/hr_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/common.dart';
import '../../widgets/employee_avatar.dart';
import '../../widgets/sub_page_scaffold.dart';
import 'widgets/profile_photo_picker.dart';

/// The 3 info pages under Profile. `name` is used in the URL.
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

  Future<void> _logOut(BuildContext context) async {
    final ok = await showConfirm(context, 'Log Out', 'Do you want to log out?');
    if (ok && context.mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(currentEmployeeProvider);

    return SubPageScaffold(
      title: 'Profile',
      body: AsyncBody(
        value: async,
        onRetry: () => ref.invalidate(currentEmployeeProvider),
        builder: (me) => ListView(
          padding: const EdgeInsets.all(10),
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Tap the photo (or the camera badge) to change it.
                  Tooltip(
                    message: 'Change profile photo',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () =>
                          changeProfilePhoto(context, ref, hasPhoto: me.photo != null),
                      child: Stack(
                        children: [
                          EmployeeAvatar(employee: me, radius: 42),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.accent,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.canvas, width: 2),
                              ),
                              child: const Icon(
                                Icons.photo_camera_outlined,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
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
                      onTap: () => context.push('/profile/${section.name}'),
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
            SecondaryButton(label: 'Log Out', onPressed: () => _logOut(context)),
          ],
        ),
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
            Icon(icon, size: 22, color: AppColors.accent),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
            const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

/// One info page: key/value rows (HTML: pages.info).
class ProfileInfoScreen extends ConsumerWidget {
  final ProfileSection section;

  const ProfileInfoScreen({super.key, required this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(currentEmployeeProvider);
    return SubPageScaffold(
      title: section.title,
      body: AsyncBody(
        value: async,
        onRetry: () => ref.invalidate(currentEmployeeProvider),
        builder: (me) {
          final rows = section.rowsFor(me).entries.toList();
          return ListView(
            padding: const EdgeInsets.all(10),
            children: [
              AppCard(
                child: Column(
                  children: [
                    for (final (i, row) in rows.indexed)
                      KeyValueRow(
                        label: row.key,
                        text: row.value.isEmpty ? '—' : row.value,
                        showDivider: i < rows.length - 1,
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
