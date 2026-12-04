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

  @override
  void didUpdateWidget(SlidingBranchContainer old) {
    super.didUpdateWidget(old);
    if (old.currentIndex == widget.currentIndex) return;
    _previous = old.currentIndex;
    _direction = widget.currentIndex > old.currentIndex ? 1 : -1;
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
    final incoming = Tween(begin: Offset(_direction, 0), end: Offset.zero).animate(_curve);
    final outgoing = Tween(begin: Offset.zero, end: Offset(-_direction, 0)).animate(_curve);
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
                    child: widget.children[i],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
