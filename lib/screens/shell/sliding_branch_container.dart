import 'package:material_ui/material_ui.dart';

/// Holds the tab pages (each keeps its state, like an IndexedStack). On a tab
/// change the new page slides in from the side of the tapped tab while the
/// old one slides out: one 280 ms animation that only moves the pages.
class SlidingBranchContainer extends StatefulWidget {
  final int currentIndex;
  final List<Widget> children;

  const SlidingBranchContainer({super.key, required this.currentIndex, required this.children});

  @override
  State<SlidingBranchContainer> createState() => _SlidingBranchContainerState();
}

class _SlidingBranchContainerState extends State<SlidingBranchContainer>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  )..addStatusListener((status) {
      // Hide the page that slid out.
      if (status == AnimationStatus.completed) setState(() {});
    });
  late final _curve = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  late int _previous = widget.currentIndex;
  double _direction = 1; // 1: the new page comes from the right
  Offset _incomingStart = const Offset(1, 0);
  Offset _outgoingStart = Offset.zero;

  /// Where page [index] is drawn now, while a slide runs; null when it is not moving.
  Offset? _slidingOffsetOf(int index, int current) {
    if (!_controller.isAnimating) return null;
    final t = _curve.value;
    if (index == current) return Offset.lerp(_incomingStart, Offset.zero, t);
    if (index == _previous) return Offset.lerp(_outgoingStart, Offset(-_direction, 0), t);
    return null;
  }

  @override
  void didUpdateWidget(SlidingBranchContainer old) {
    super.didUpdateWidget(old);
    if (old.currentIndex == widget.currentIndex) return;
    final direction = widget.currentIndex > old.currentIndex ? 1.0 : -1.0;
    // A tap mid-slide carries on from where the pages are, instead of snapping them.
    final outgoingStart = _slidingOffsetOf(old.currentIndex, old.currentIndex) ?? Offset.zero;
    final incomingStart = _slidingOffsetOf(widget.currentIndex, old.currentIndex) ?? Offset(direction, 0);
    _outgoingStart = outgoingStart;
    _incomingStart = incomingStart;
    _previous = old.currentIndex;
    _direction = direction;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sliding = _controller.isAnimating;
    final incoming = Tween(begin: _incomingStart, end: Offset.zero).animate(_curve);
    final outgoing = Tween(begin: _outgoingStart, end: Offset(-_direction, 0)).animate(_curve);
    return ClipRect(
      child: Stack(
        children: [
          for (var i = 0; i < widget.children.length; i++)
            // Same widgets every build, so no page loses its state.
            Offstage(
              offstage: i != widget.currentIndex && !(sliding && i == _previous),
              child: TickerMode(
                enabled: i == widget.currentIndex,
                child: IgnorePointer(
                  ignoring: i != widget.currentIndex,
                  child: SlideTransition(
                    position: i == widget.currentIndex
                        ? incoming
                        : i == _previous && sliding
                            ? outgoing
                            : const AlwaysStoppedAnimation(Offset.zero),
                    // Moved as a cached picture, not repainted on every frame of the slide.
                    child: RepaintBoundary(child: widget.children[i]),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
