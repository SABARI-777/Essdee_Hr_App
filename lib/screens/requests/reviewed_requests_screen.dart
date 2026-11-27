import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/hr_request.dart';
import '../../models/request_history_query.dart';
import '../../providers/hr_providers.dart';
import '../../providers/paged.dart';
import '../../widgets/common.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/paged_list_view.dart';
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

  /// "PRIYA · From 01/10/2026 · To 31/10/2026"
  String describe() => [
        employee ?? 'All employees',
        if (from != null) 'From ${formatNumericDate(from!)}',
        if (to != null) 'To ${formatNumericDate(to!)}',
      ].join(' · ');
}

/// Team requests I already approved or rejected (HTML: pages.approved).
/// Loaded page by page; status and filter are sent to the server.
class ReviewedRequestsScreen extends ConsumerStatefulWidget {
  final RequestCategory category;

  const ReviewedRequestsScreen({super.key, required this.category});

  @override
  ConsumerState<ReviewedRequestsScreen> createState() => _ReviewedRequestsScreenState();
}

class _ReviewedRequestsScreenState extends ConsumerState<ReviewedRequestsScreen> {
  RequestStatus _status = RequestStatus.approved;
  ReviewFilter _filter = const ReviewFilter();

  RequestHistoryQuery get _query => RequestHistoryQuery(
        source: RequestHistorySource.reviewed,
        category: widget.category,
        status: _status,
        employeeName: _filter.employee,
        from: _filter.from,
        to: _filter.to,
      );

  Future<void> _openFilter(List<String> employees) async {
    final result = await showDialog<ReviewFilter>(
      context: context,
      builder: (_) => _FilterDialog(initial: _filter, employees: employees),
    );
    if (result != null) setState(() => _filter = result);
  }

  /// Employees to filter by: the newest reviewed requests plus every
  /// page loaded so far.
  List<String> _employees(PagedState<HrRequest>? page) {
    final team = ref.watch(teamRequestsProvider).value ?? const [];
    return {
      for (final r in team)
        if (r.status.isFinal && r.category == widget.category) r.employee,
      for (final r in page?.items ?? const <HrRequest>[]) r.employee,
    }.toList()
      ..sort();
  }

  @override
  Widget build(BuildContext context) {
    final provider = requestHistoryProvider(_query);
    final value = ref.watch(provider);

    return SubPageScaffold(
      title: 'Approved and Rejected Requests',
      actions: [
        IconButton(
          tooltip: 'Filter',
          onPressed: () => _openFilter(_employees(value.value)),
          icon: Icon(
            Icons.filter_alt_outlined,
            color: _filter.isEmpty ? AppColors.ink : AppColors.accent,
          ),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: ChoiceChipsRow(
              options: const ['Approved', 'Rejected'],
              selected: _status.label,
              onSelected: (s) => setState(() => _status =
                  s == 'Approved' ? RequestStatus.approved : RequestStatus.rejected),
            ),
          ),
          if (!_filter.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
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
          Expanded(
            child: PagedListView<HrRequest>(
              value: value,
              itemBuilder: (r) => RequestTile(
                request: r,
                showEmployee: true,
                onTap: () => showRequestDetails(context, ref, r, canReview: false),
              ),
              onLoadMore: () => ref.read(provider.notifier).loadMore(),
              onRetryLoadMore: () => ref.read(provider.notifier).retryLoadMore(),
              onRetry: () => ref.invalidate(provider),
              onRefresh: () => ref.refresh(provider.future),
            ),
          ),
        ],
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
