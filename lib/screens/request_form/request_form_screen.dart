import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../providers/core/device_providers.dart';
import '../../providers/core/service_providers.dart';
import '../../utils/open_file/open_file_error.dart';
import '../../providers/employee/employee_providers.dart';
import '../../providers/requests/request_providers.dart';
import '../../widgets/widgets.dart';
import '../../models/models.dart';
import 'widgets/approval_card.dart';
import 'widgets/attachments_card.dart';
import 'widgets/comp_off_details_card.dart';
import 'widgets/employee_details_card.dart';
import 'widgets/leave_details_card.dart';
import 'widgets/miss_punch_details_card.dart';
import 'widgets/permission_details_card.dart';

/// New form (`/request/new/leave`) or existing request (`/request/L101`).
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

    // A failed background refetch keeps the loaded value: the form (and what was typed) stays.
    final isLoaded = me.hasValue && approvers.hasValue && request.hasValue;
    final loadError = me.error ?? approvers.error ?? request.error;
    if (!isLoaded && loadError != null) {
      return SubPageScaffold(
        title: title,
        body: AsyncBody<void>(
          value: AsyncError(loadError, StackTrace.current),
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
    if (!isLoaded) {
      return SubPageScaffold(
        title: title,
        body: const SingleChildScrollView(child: SkeletonForm()),
      );
    }
    if (requestId != null && request.value == null) {
      return SubPageScaffold(
        title: title,
        body: const Center(child: Text('This request is no longer available.')),
      );
    }

    return _RequestForm(
      // Fresh form state when the request changes (e.g. approved).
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
  bool _hasChanges = false; // asks before Back throws them away
  // One id per form, so a Save retry after a failed upload updates the same request.
  final String _draftId = 'N${DateTime.now().microsecondsSinceEpoch}';

  HrRequest? get _existing => widget.existing;
  RequestCategory get _category => widget.category;

  /// Someone else's pending request that waits for me.
  bool get _isReview =>
      _existing != null &&
      _existing!.employeeId != widget.me.id &&
      _existing!.status == RequestStatus.pending;

  bool get _locked => _existing != null && (_existing!.status.isFinal || _isReview);

  @override
  void initState() {
    super.initState();
    final r = _existing;
    _reason = TextEditingController(text: r?.reason ?? '')..addListener(_markChanged);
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

  void _markChanged() {
    if (!_hasChanges) setState(() => _hasChanges = true);
  }

  Future<void> _confirmLeave() async {
    if (!await confirmLeaveWithoutSaving(context) || !mounted) return;
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  int _minutes(String hhmm) {
    final p = hhmm.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  /// Permission, miss punch and comp off are for today or earlier, also in drafts saved before.
  String? _futureProblem(DateTime now) {
    final today = DateUtils.dateOnly(now);
    bool isFuture(DateTime? day) => day != null && DateUtils.dateOnly(day).isAfter(today);
    final isPunchLaterToday =
        _from != null && DateUtils.isSameDay(_from, now) && _punch != null && _minutes(_punch!) > now.hour * 60 + now.minute;
    return switch (_category) {
      RequestCategory.permission when isFuture(_from) || isFuture(_to) =>
        'A permission can only be for today or an earlier day.',
      RequestCategory.missPunch when isFuture(_from) => 'A miss punch can only be for today or an earlier day.',
      RequestCategory.missPunch when isPunchLaterToday => 'The punch time is later than now.',
      RequestCategory.compOff when isFuture(_worked) || isFuture(_from) =>
        'Comp off dates can only be today or earlier.',
      _ => null,
    };
  }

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
    } else if (_approver?.trim().isEmpty ?? true) {
      missing = 'Please choose an approver';
    }
    if (missing != null) {
      showMessage(context, missing);
      return false;
    }
    if (_futureProblem(DateTime.now()) case final problem?) {
      await showNotice(context, 'Check dates', problem);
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
    // Comp off may cross midnight (a 22:00–06:00 night shift); it only can't be zero long.
    final badTimes = sameDayPermission
        ? _minutes(_end!) <= _minutes(_start!)
        : c == RequestCategory.compOff && _minutes(_end!) == _minutes(_start!);
    if (badTimes) {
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
      id: _existing?.id ?? _draftId,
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

  /// Checked against my requests on the server, since my lists hold only the newest ones.
  Future<String?> _findConflict(HrRequest request) async {
    if (request.category == RequestCategory.compOff) return null;
    final mine = await ref
        .read(requestServiceProvider)
        .fetchMyRequestsBetween(request.fromDate, request.toDate ?? request.fromDate);
    return findConflict(request, mine);
  }

  Future<void> _save() async {
    if (!await _validate() || !mounted) return;
    setState(() => _saving = true);
    try {
      final request = _buildRequest();
      final conflict = await _findConflict(request);
      if (conflict != null) {
        if (!mounted) return;
        setState(() => _saving = false); // no spinner behind the message
        await showNotice(context, 'Clashes with another request', conflict);
        return;
      }
      await RequestActions(ref).saveRequest(request);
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

  Future<void> _delete() async {
    final done = await deleteDraftWithConfirm(context, ref, _existing!);
    if (done && mounted) context.pop();
  }

  Future<void> _pickAttachments() async {
    final List<Attachment> picked;
    try {
      picked = await ref.read(attachmentPickerProvider).pick();
    } catch (_) {
      if (mounted) showMessage(context, "Couldn't open the file picker.");
      return;
    }
    if (!mounted || picked.isEmpty) return;

    final tooBig = picked.where((f) => f.isTooLarge).toList();
    final already = {for (final a in _attachments) '${a.name}:${a.sizeBytes}'};
    final fresh = picked
        .where((f) => !f.isTooLarge)
        .where((f) => !already.contains('${f.name}:${f.sizeBytes}'))
        .toList();

    setState(() {
      _attachments.addAll(fresh);
      _hasChanges |= fresh.isNotEmpty;
    });
    if (tooBig.isNotEmpty) {
      showMessage(
        context,
        '${tooBig.map((f) => f.name).join(', ')}: larger than 10 MB, not attached.',
      );
    }
  }

  /// Files being opened: a second tap while one downloads does nothing.
  final _opening = <Attachment>{};

  /// Shows the file so the employee or approver can check it.
  Future<void> _openAttachment(Attachment file) async {
    if (!_opening.add(file)) return;
    final url = file.url;
    try {
      final bytes = file.bytes ??
          (file.path == null && url != null ? await ref.read(requestServiceProvider).downloadAttachment(url) : null);
      if (!mounted) return; // left the page while it downloaded
      await ref.read(fileOpenerProvider)(file.name, bytes: bytes, path: file.path);
    } catch (e) {
      if (!mounted) return;
      showMessage(context, e is OpenFileError ? e.message : readableError(e, "Couldn't open ${file.name}. Try again."));
    } finally {
      _opening.remove(file);
    }
  }

  /// null = field disabled (locked form).
  ValueChanged<T>? _edit<T>(void Function(T) apply) =>
      _locked ? null : (T v) => setState(() {
            apply(v);
            _hasChanges = true;
          });

  void _setFromKeepingRange(DateTime d) {
    _from = d;
    if (_to == null || _to!.isBefore(d)) _to = d;
  }

  @override
  Widget build(BuildContext context) {
    final r = _existing;
    // Save, Delete and review leave with context.pop, which this does not stop.
    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: SubPageScaffold(
      title: '${r == null ? 'New ' : ''}${_category.formTitle}',
      bottomButtons: _bottomButtons(),
      actions: [
        // My own pending request: it can still be deleted.
        if (r != null && !_locked)
          IconButton(
            tooltip: 'Delete request',
            icon: const Icon(Icons.delete_outline_rounded, size: 22, color: AppColors.bad),
            // Tinted circle so the icon stands out in the app bar.
            style: IconButton.styleFrom(
              backgroundColor: AppColors.bad.withValues(alpha: 0.12),
              shape: const CircleBorder(side: BorderSide(color: AppColors.bad, width: 1)),
              fixedSize: const Size.square(38),
            ),
            onPressed: _saving ? null : _delete,
          ),
      ],
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          if (r != null && _category == RequestCategory.leave) EmployeeDetailsCard(request: r),
          _detailsCard(),
          ApprovalCard(
            category: _category,
            approvers: widget.approvers,
            approver: _approver,
            existing: r,
            onApproverChanged: _edit((v) => _approver = v),
          ),
          AttachmentsCard(
            attachments: _attachments,
            onAttach: _locked ? null : _pickAttachments,
            onRemove: _edit((i) => _attachments.removeAt(i)),
            onOpen: _openAttachment,
          ),
        ],
      ),
      ),
    );
  }

  List<Widget>? _bottomButtons() {
    if (_isReview) {
      return [
        SecondaryButton(label: 'Reject', onPressed: () => _review(RequestStatus.rejected)),
        PrimaryButton(label: 'Approve', onPressed: () => _review(RequestStatus.approved)),
      ];
    }
    if (_locked) return null;
    return [
      PrimaryButton(
        label: _existing == null ? 'Save request' : 'Save changes',
        busy: _saving,
        onPressed: _save,
      ),
    ];
  }

  Widget _detailsCard() {
    final reasonField = TextAreaField(
      label: _category == RequestCategory.permission ? 'Purpose' : 'Reason',
      controller: _reason,
      enabled: !_locked,
    );
    return switch (_category) {
      RequestCategory.leave => LeaveDetailsCard(
          type: _type,
          fromDate: _from,
          toDate: _to,
          halfDay: _halfDay,
          halfDayDate: _halfDayDate,
          reasonField: reasonField,
          onTypeChanged: _edit((v) => _type = v),
          onFromDateChanged: _edit(_setFromKeepingRange),
          onToDateChanged: _edit((d) => _to = d),
          onHalfDayChanged: _edit((bool? v) {
            _halfDay = v ?? false;
            _halfDayDate = _halfDay ? (_halfDayDate ?? _from) : null;
          }),
          onHalfDayDateChanged: _edit((d) => _halfDayDate = d),
        ),
      RequestCategory.permission => PermissionDetailsCard(
          type: _type,
          fromDate: _from,
          toDate: _to,
          startTime: _start,
          endTime: _end,
          reasonField: reasonField,
          onTypeChanged: _edit((v) => _type = v),
          onFromDateChanged: _edit(_setFromKeepingRange),
          onToDateChanged: _edit((d) => _to = d),
          onStartTimeChanged: _edit((t) => _start = t),
          onEndTimeChanged: _edit((t) => _end = t),
        ),
      RequestCategory.missPunch => MissPunchDetailsCard(
          date: _from,
          punchTime: _punch,
          missedPunch: _missed,
          reasonField: reasonField,
          onDateChanged: _edit((d) => _from = d),
          onPunchTimeChanged: _edit((t) => _punch = t),
          onMissedPunchChanged: _edit((v) => _missed = v),
        ),
      RequestCategory.compOff => CompOffDetailsCard(
          workedDate: _worked,
          leaveDate: _from,
          startTime: _start,
          endTime: _end,
          reasonField: reasonField,
          onWorkedDateChanged: _edit((d) => _worked = d),
          onLeaveDateChanged: _edit((d) => _from = d),
          onStartTimeChanged: _edit((t) => _start = t),
          onEndTimeChanged: _edit((t) => _end = t),
        ),
    };
  }
}
