import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/employee.dart';
import '../../models/hr_request.dart';
import '../../providers/device_providers.dart';
import '../../providers/hr_actions.dart';
import '../../providers/hr_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/request_details_sheet.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/sub_page_scaffold.dart';

/// Opens either:
///  - a NEW request form: `/request/new/leave`  -> [category] given
///  - an EXISTING request: `/request/L101`      -> [requestId] given
///
/// This widget only loads what the form needs (me, approvers, the request),
/// then hands it to [_RequestForm], which holds the editable state.
class RequestFormScreen extends ConsumerWidget {
  final RequestCategory? category;
  final String? requestId;

  const RequestFormScreen.create({super.key, required RequestCategory this.category})
      : requestId = null;

  const RequestFormScreen.edit({super.key, required String this.requestId})
      : category = null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentEmployeeProvider);
    final approvers = ref.watch(approversProvider);
    final request = requestId == null
        ? const AsyncData<HrRequest?>(null)
        : ref.watch(requestByIdProvider(requestId!));

    final title = category != null
        ? 'New ${category!.formTitle}'
        : request.value?.category.formTitle ?? 'Request';

    if (me.hasError || approvers.hasError || request.hasError) {
      return SubPageScaffold(
        title: title,
        body: AsyncBody<void>(
          value: AsyncError('load failed', StackTrace.current),
          builder: (_) => const SizedBox(),
          onRetry: () {
            ref.invalidate(currentEmployeeProvider);
            ref.invalidate(approversProvider);
            ref.invalidate(myRequestsProvider);
            ref.invalidate(teamRequestsProvider);
          },
          errorText: "Couldn't load the request",
        ),
      );
    }
    if (!me.hasValue || !approvers.hasValue || !request.hasValue) {
      return SubPageScaffold(
        title: title,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (requestId != null && request.value == null) {
      return SubPageScaffold(
        title: title,
        body: const Center(child: Text('This request is no longer available.')),
      );
    }

    return _RequestForm(
      // key: if the request changes (e.g. approved), start a fresh form state
      key: ValueKey('${requestId ?? category}:${request.value?.status}'),
      me: me.value!,
      approvers: approvers.value!,
      existing: request.value,
      category: category ?? request.value!.category,
    );
  }
}

class _RequestForm extends ConsumerStatefulWidget {
  final Employee me;
  final List<String> approvers;
  final HrRequest? existing;
  final RequestCategory category;

  const _RequestForm({
    super.key,
    required this.me,
    required this.approvers,
    required this.existing,
    required this.category,
  });

  @override
  ConsumerState<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends ConsumerState<_RequestForm> {
  // Editable values (start from the existing request, if any).
  String? _type;
  DateTime? _from;
  DateTime? _to;
  bool _halfDay = false;
  DateTime? _halfDayDate;
  String? _start;
  String? _end;
  String? _punch;
  String _missed = 'Check In';
  DateTime? _worked;
  String? _approver;
  late final TextEditingController _reason;
  List<Attachment> _attachments = [];
  bool _saving = false;

  HrRequest? get _existing => widget.existing;
  RequestCategory get _category => widget.category;

  /// Someone else's pending request that waits for me.
  bool get _isReview =>
      _existing != null &&
      _existing!.employeeId != widget.me.id &&
      _existing!.status == RequestStatus.pending;

  /// Can't edit: already approved/rejected, or I'm only reviewing it.
  bool get _locked => _existing != null && (_existing!.status.isFinal || _isReview);

  @override
  void initState() {
    super.initState();
    final r = _existing;
    _reason = TextEditingController(text: r?.reason ?? '');
    if (r != null) {
      _type = r.type.isEmpty ? null : r.type;
      _from = r.fromDate;
      _to = r.toDate;
      _halfDay = r.halfDay;
      _halfDayDate = r.halfDayDate;
      _start = r.startTime;
      _end = r.endTime;
      _punch = r.punchTime;
      _missed = r.missedPunch;
      _worked = r.workedDate;
      _approver = r.approver;
      _attachments = [...r.attachments];
    } else {
      _approver = widget.approvers.firstOrNull; // the server's default approver comes first
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  // ---------------- validation + save ----------------

  int _minutes(String hhmm) {
    final p = hhmm.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  /// Shows what is wrong and returns false; true when everything is OK.
  Future<bool> _validate() async {
    final c = _category;
    String? missing;
    if ((c == RequestCategory.leave || c == RequestCategory.permission) && _type == null) {
      missing = 'Please select ${c == RequestCategory.leave ? 'leave' : 'permission'} type';
    } else if (c == RequestCategory.compOff && _worked == null) {
      missing = 'Please select worked date';
    } else if (_from == null) {
      missing = 'Please select a date';
    } else if (c == RequestCategory.missPunch && _punch == null) {
      missing = 'Please select punch time';
    } else if ((c == RequestCategory.permission || c == RequestCategory.compOff) &&
        (_start == null || _end == null)) {
      missing = 'Please select start and end time';
    } else if (_reason.text.trim().isEmpty) {
      missing = 'Please enter ${c == RequestCategory.permission ? 'purpose' : 'reason'}';
    } else if (_approver == null) {
      missing = 'Please choose an approver';
    }
    if (missing != null) {
      showMessage(context, missing);
      return false;
    }

    final to = _to ?? _from!;
    if ((c == RequestCategory.leave || c == RequestCategory.permission) &&
        to.isBefore(_from!)) {
      await showNotice(context, 'Check dates', 'End date must be on or after start date.');
      return false;
    }
    if (c == RequestCategory.leave && _halfDay) {
      final hd = _halfDayDate ?? _from!;
      if (hd.isBefore(_from!) || hd.isAfter(to)) {
        await showNotice(context, 'Check half day date',
            'Half day date must be within the leave dates.');
        return false;
      }
    }
    final sameDayPermission =
        c == RequestCategory.permission && !to.isAfter(_from!);
    if ((c == RequestCategory.compOff || sameDayPermission) &&
        _minutes(_end!) <= _minutes(_start!)) {
      await showNotice(context, 'Check times', 'End time must be after start time.');
      return false;
    }
    if (_approver == widget.me.name) {
      await showNotice(context, 'Approver', 'Please choose an approver other than yourself');
      return false;
    }
    return true;
  }

  HrRequest _buildRequest() {
    final c = _category;
    final hasRange = c == RequestCategory.leave || c == RequestCategory.permission;
    final usesTimes = c == RequestCategory.permission || c == RequestCategory.compOff;
    return HrRequest(
      id: _existing?.id ?? 'N${DateTime.now().millisecondsSinceEpoch}',
      category: c,
      employee: widget.me.name,
      employeeId: widget.me.id,
      type: hasRange ? _type! : '',
      fromDate: _from!,
      toDate: hasRange ? (_to ?? _from) : null,
      halfDay: c == RequestCategory.leave && _halfDay,
      halfDayDate: c == RequestCategory.leave && _halfDay ? (_halfDayDate ?? _from) : null,
      startTime: usesTimes ? _start : null,
      endTime: usesTimes ? _end : null,
      punchTime: c == RequestCategory.missPunch ? _punch : null,
      missedPunch: _missed,
      workedDate: c == RequestCategory.compOff ? _worked : null,
      reason: _reason.text.trim(),
      approver: _approver!,
      postingDate: _existing?.postingDate ?? DateTime.now(),
      company: widget.me.company,
      department: widget.me.department,
      attachments: _attachments,
    );
  }

  Future<void> _save() async {
    if (!await _validate() || !mounted) return;
    setState(() => _saving = true);
    try {
      await HrActions(ref).saveRequest(_buildRequest());
      if (!mounted) return;
      showMessage(context, 'Request saved.');
      context.pop();
    } catch (e) {
      if (mounted) showMessage(context, readableError(e, "Couldn't save the request. Try again."));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _review(RequestStatus decision) async {
    final done = await reviewWithConfirm(context, ref, _existing!, decision);
    if (done && mounted) context.pop();
  }

  // ---------------- attachments ----------------

  static const _maxFileBytes = 10 * 1024 * 1024; // 10 MB (Frappe's default limit)

  bool _isImage(String name) =>
      RegExp(r'\.(jpe?g|png|heic|webp)$', caseSensitive: false).hasMatch(name);

  Future<void> _pickAttachments() async {
    final List<Attachment> picked;
    try {
      picked = await ref.read(attachmentPickerProvider).pick();
    } catch (_) {
      if (mounted) showMessage(context, "Couldn't open the file picker.");
      return;
    }
    if (!mounted || picked.isEmpty) return; // cancelled

    final tooBig = picked.where((f) => f.sizeBytes > _maxFileBytes).toList();
    final already = {for (final a in _attachments) '${a.name}:${a.sizeBytes}'};
    final fresh = picked
        .where((f) => f.sizeBytes <= _maxFileBytes)
        .where((f) => !already.contains('${f.name}:${f.sizeBytes}'))
        .toList();

    setState(() => _attachments.addAll(fresh));
    if (tooBig.isNotEmpty) {
      showMessage(
        context,
        '${tooBig.map((f) => f.name).join(', ')}: larger than 10 MB, not attached.',
      );
    }
  }

  // ---------------- UI ----------------

  /// null = field disabled (locked form).
  ValueChanged<T>? _edit<T>(void Function(T) apply) =>
      _locked ? null : (T v) => setState(() => apply(v));

  @override
  Widget build(BuildContext context) {
    final r = _existing;
    return SubPageScaffold(
      title: '${r == null ? 'New ' : ''}${_category.formTitle}',
      bottomButtons: _isReview
          ? [
              SecondaryButton(
                label: 'Reject',
                onPressed: () => _review(RequestStatus.rejected),
              ),
              PrimaryButton(
                label: 'Accept',
                onPressed: () => _review(RequestStatus.approved),
              ),
            ]
          : _locked
              ? null
              : [
                  PrimaryButton(
                    label: r == null ? 'Save request' : 'Save changes',
                    busy: _saving,
                    onPressed: _save,
                  ),
                ],
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          if (r != null && _category == RequestCategory.leave)
            FormSectionCard(
              title: 'Employee details',
              children: [
                ReadOnlyField(label: 'Employee', value: r.employee),
                ReadOnlyField(label: 'Employee Name', value: r.employee),
                ReadOnlyField(label: 'Company', value: r.company),
                ReadOnlyField(label: 'Department', value: r.department),
              ],
            ),
          _detailsCard(),
          _approvalCard(),
          _attachmentsCard(),
        ],
      ),
    );
  }

  Widget _detailsCard() {
    final reason = TextAreaField(
      label: _category == RequestCategory.permission ? 'Purpose' : 'Reason',
      controller: _reason,
      enabled: !_locked,
    );

    switch (_category) {
      case RequestCategory.leave:
        final total = leaveDays(_from, _to ?? _from, _halfDay) ?? 0;
        final types = ref.watch(leaveTypesProvider).value ?? const <String>[];
        return FormSectionCard(
          title: 'Leave details',
          children: [
            DropdownField(
              label: 'Leave Type',
              // Keep a saved type selectable even if it has no allocation now.
              options: [...types, if (_type != null && !types.contains(_type)) _type!],
              value: _type,
              onChanged: _edit((v) => _type = v),
            ),
            TwoColumns(
              left: DateField(
                label: 'From Date',
                value: _from,
                onChanged: _edit((d) {
                  _from = d;
                  // Keep "to" valid: same day when empty or before from.
                  if (_to == null || _to!.isBefore(d)) _to = d;
                }),
              ),
              right: DateField(
                label: 'To Date',
                value: _to ?? _from,
                onChanged: _edit((d) => _to = d),
              ),
            ),
            CheckboxListTile(
              value: _halfDay,
              onChanged: _locked
                  ? null
                  : (v) => setState(() {
                        _halfDay = v ?? false;
                        _halfDayDate = _halfDay ? (_halfDayDate ?? _from) : null;
                      }),
              title: const Text('Half day', style: TextStyle(fontSize: 13)),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
            ),
            if (_halfDay)
              DateField(
                label: 'Half day date',
                value: _halfDayDate ?? _from,
                onChanged: _edit((d) => _halfDayDate = d),
              ),
            ReadOnlyField(label: 'Total Leave Days', value: formatDays(total)),
            reason,
          ],
        );
      case RequestCategory.permission:
        return FormSectionCard(
          title: 'Permission details',
          children: [
            DropdownField(
              label: 'Permission Type',
              options: permissionTypes,
              value: _type,
              onChanged: _edit((v) => _type = v),
            ),
            TwoColumns(
              left: DateField(
                label: 'Start Date',
                value: _from,
                onChanged: _edit((d) {
                  _from = d;
                  if (_to == null || _to!.isBefore(d)) _to = d;
                }),
              ),
              right: TimeField(
                label: 'Start Time',
                value: _start,
                onChanged: _edit((t) => _start = t),
              ),
            ),
            TwoColumns(
              left: DateField(
                label: 'End Date',
                value: _to ?? _from,
                onChanged: _edit((d) => _to = d),
              ),
              right: TimeField(
                label: 'End Time',
                value: _end,
                onChanged: _edit((t) => _end = t),
              ),
            ),
            reason,
          ],
        );
      case RequestCategory.missPunch:
        return FormSectionCard(
          title: 'Punch details',
          children: [
            TwoColumns(
              left: DateField(
                label: 'Date of Miss Punch',
                value: _from,
                onChanged: _edit((d) => _from = d),
              ),
              right: TimeField(
                label: 'Punch Time',
                value: _punch,
                onChanged: _edit((t) => _punch = t),
              ),
            ),
            DropdownField(
              label: 'Missed Time',
              options: missedPunchOptions,
              value: _missed,
              onChanged: _edit((v) => _missed = v),
            ),
            reason,
          ],
        );
      case RequestCategory.compOff:
        return FormSectionCard(
          title: 'Comp Off details',
          children: [
            TwoColumns(
              left: DateField(
                label: 'Worked Date',
                value: _worked,
                onChanged: _edit((d) => _worked = d),
              ),
              right: DateField(
                label: 'Leave Date',
                value: _from,
                onChanged: _edit((d) => _from = d),
              ),
            ),
            TwoColumns(
              left: TimeField(
                label: 'Start Time',
                value: _start,
                onChanged: _edit((t) => _start = t),
              ),
              right: TimeField(
                label: 'End Time',
                value: _end,
                onChanged: _edit((t) => _end = t),
              ),
            ),
            reason,
          ],
        );
    }
  }

  Widget _approvalCard() {
    final r = _existing;
    // Make sure the saved approver is in the list even if it's not "mine".
    final options = {...widget.approvers, ?_approver}.toList();
    return FormSectionCard(
      title: 'Approval',
      children: [
        DropdownField(
          label: _category == RequestCategory.permission
              ? 'Approver'
              : '${_category.approverPrefix} Approver Name',
          required: false,
          options: options,
          value: _approver,
          onChanged: _edit((v) => _approver = v),
        ),
        if (r != null) ...[
          ReadOnlyField(
            label: 'Posting Date',
            value: r.postingDate == null ? '—' : formatNumericDate(r.postingDate!),
          ),
          FieldLabel(text: 'Status', child: StatusBadge(status: r.status)),
        ],
      ],
    );
  }

  Widget _attachmentsCard() {
    return FormSectionCard(
      title: 'Attachments',
      children: [
        if (!_locked)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SecondaryButton(
              label: 'Attach images or documents',
              icon: Icons.attach_file_rounded,
              onPressed: _pickAttachments,
            ),
          ),
        if (_attachments.isEmpty)
          const Text('No attachments', style: TextStyle(fontSize: 12, color: AppColors.muted))
        else
          for (final (i, file) in _attachments.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(file.name),
              leading: Icon(
                _isImage(file.name)
                    ? Icons.image_outlined
                    : Icons.description_outlined,
                color: AppColors.mid,
              ),
              subtitle: Text(file.sizeLabel),
              trailing: _locked
                  ? null
                  : IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.close_rounded, size: 16),
                      onPressed: () => setState(() => _attachments.removeAt(i)),
                    ),
            ),
      ],
    );
  }
}
