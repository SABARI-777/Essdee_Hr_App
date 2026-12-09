import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/core/cache.dart';
import '../../providers/employee/employee_providers.dart';
import '../../providers/evaluation/evaluation_providers.dart';
import '../../providers/requests/request_providers.dart';

/// Reloads the lists when the app comes back after [after] or more in the background,
/// since shown data is not reloaded on a timer.
class RefreshWhenBack extends ConsumerStatefulWidget {
  final Duration after;
  final Widget child;

  const RefreshWhenBack({super.key, this.after = listCacheDuration, required this.child});

  @override
  ConsumerState<RefreshWhenBack> createState() => _RefreshWhenBackState();
}

class _RefreshWhenBackState extends ConsumerState<RefreshWhenBack> {
  late final AppLifecycleListener _lifecycle;
  DateTime? _hiddenAt;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: () => _hiddenAt = DateTime.now(), onShow: _onShow);
  }

  void _onShow() {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    if (hiddenAt == null || DateTime.now().difference(hiddenAt) < widget.after) return;
    refreshRequests(ref.invalidate);
    ref.invalidate(evaluationProvider);
    ref.invalidate(currentEmployeeProvider);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
