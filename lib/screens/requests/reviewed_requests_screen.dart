import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/hr_request.dart';
import '../../providers/hr_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/request_details_sheet.dart';
import '../../widgets/request_tile.dart';
import '../../widgets/sub_page_scaffold.dart';

/// Filter chosen in the filter dialog. Empty = no filter.
class ReviewFilter {
  final String? employee;
  final DateTime? from;
  final DateTime? to;

  const ReviewFilter({this.employee, this.from, this.to});

  bool get isEmpty => employee == null && from == null && to == null;

  bool matches(HrRequest r) =>
      (employee == null || r.employee == employee) &&
      (from == null || !r.fromDate.isBefore(from!)) &&
      (to == null || !r.fromDate.isAfter(to!));

  /// "PRIYA · From 01/10/2026 · To 31/10/2026"
  String describe() => [
        employee ?? 'All employees',
        if (from != null) 'From ${formatNumericDate(from!)}',
        if (to != null) 'To ${formatNumericDate(to!)}',
      ].join(' · ');
}

/// Team requests I already approved or rejected (HTML: pages.approved).
class ReviewedRequestsScreen extends ConsumerStatefulWidget {
  final RequestCategory category;

  const ReviewedRequestsScreen({super.key, required this.category});

  @override
  ConsumerState<ReviewedRequestsScreen> createState() => _ReviewedRequestsScreenState();
}

class _ReviewedRequestsScreenState extends ConsumerState<ReviewedRequestsScreen> {
  RequestStatus _status = RequestStatus.approved;
  ReviewFilter _filter = const ReviewFilter();

  Future<void> _openFilter(List<String> employees) async {
    final result = await showDialog<ReviewFilter>(
      context: context,
      builder: (_) => _FilterDialog(initial: _filter, employees: employees),
    );
    if (result != null) setState(() => _filter = result);
  }

  @override
  Widget build(BuildContext context) {
    final teamAsync = ref.watch(teamRequestsProvider);
    final reviewed = teamAsync.value?.where((r) => r.status.isFinal).toList() ?? [];
    final employees = {for (final r in reviewed) r.employee}.toList()..sort();

    return SubPageScaffold(
      title: 'Approved and Rejected Requests',
      actions: [
        IconButton(
          tooltip: 'Filter',
          onPressed: () => _openFilter(employees),
          icon: Icon(
            Icons.filter_alt_outlined,
            color: _filter.isEmpty ? AppColors.ink : AppColors.accent,
          ),
        ),
      ],
      body: AsyncBody(
        value: teamAsync,
        onRetry: () => ref.invalidate(teamRequestsProvider),
        onRefresh: () => ref.refresh(teamRequestsProvider.future),
        builder: (_) {
          final list = reviewed
              .where((r) =>
                  r.category == widget.category &&
                  r.status == _status &&
                  _filter.matches(r))
              .toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(10),
            children: [
              ChoiceChipsRow(
                options: const ['Approved', 'Rejected'],
                selected: _status.label,
                onSelected: (s) => setState(() => _status =
                    s == 'Approved' ? RequestStatus.approved : RequestStatus.rejected),
              ),
              if (!_filter.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _filter.describe(),
                          style: const TextStyle(fontSize: 12, color: AppColors.muted),
                        ),
                      ),
                      LinkButton(
                        'Clear',
                        onPressed: () => setState(() => _filter = const ReviewFilter()),
                      ),
                    ],
                  ),
                ),
              if (list.isEmpty)
                const EmptyStateCard(message: 'No matching requests')
              else
                for (final r in list)
                  RequestTile(
                    request: r,
                    showEmployee: true,
                    onTap: () => showRequestDetails(context, ref, r, canReview: false),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterDialog extends StatefulWidget {
  final ReviewFilter initial;
  final List<String> employees;

  const _FilterDialog({required this.initial, required this.employees});

  @override
  State<_FilterDialog> createState() => _FilterDialogState();
}

class _FilterDialogState extends State<_FilterDialog> {
  static const _all = 'All employees';
  late String _employee = widget.initial.employee ?? _all;
  late DateTime? _from = widget.initial.from;
  late DateTime? _to = widget.initial.to;

  void _apply() {
    if (_from != null && _to != null && _to!.isBefore(_from!)) {
      showMessage(context, 'To date must be on or after from date.');
      return;
    }
    Navigator.pop(
      context,
      ReviewFilter(employee: _employee == _all ? null : _employee, from: _from, to: _to),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Filter reviewed requests'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownField(
              label: 'Employee',
              required: false,
              options: [_all, ...widget.employees],
              value: _employee,
              onChanged: (v) => setState(() => _employee = v),
            ),
            TwoColumns(
              left: DateField(
                label: 'From',
                required: false,
                value: _from,
                onChanged: (d) => setState(() => _from = d),
              ),
              right: DateField(
                label: 'To',
                required: false,
                value: _to,
                onChanged: (d) => setState(() => _to = d),
              ),
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _apply, child: const Text('Apply filters')),
      ],
    );
  }
}
