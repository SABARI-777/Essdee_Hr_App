import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../layout/app_card.dart';

/// Pulses [child] while data loads; still when the platform disables animations.
class Skeleton extends StatefulWidget {
  final Widget child;

  const Skeleton({super.key, required this.child});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.45,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.value = 1;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Semantics(label: 'Loading', child: FadeTransition(opacity: _controller, child: widget.child));
}

class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const SkeletonBox({super.key, this.width, this.height = 12, this.radius = 6});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(radius)),
      );
}

/// Placeholder shaped like a list tile card: icon, title and subtitle.
class SkeletonTile extends StatelessWidget {
  const SkeletonTile({super.key});

  @override
  Widget build(BuildContext context) => const AppCard(
        padding: EdgeInsets.all(14),
        child: Row(
          children: [
            SkeletonBox(width: 36, height: 36, radius: 18),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FractionallySizedBox(widthFactor: 0.6, child: SkeletonBox(height: 13)),
                  SizedBox(height: 8),
                  FractionallySizedBox(widthFactor: 0.9, child: SkeletonBox(height: 10)),
                ],
              ),
            ),
          ],
        ),
      );
}

/// Column of [SkeletonTile]s; does not scroll, so it fits in slivers and sheets.
class SkeletonList extends StatelessWidget {
  final int count;
  final EdgeInsetsGeometry padding;

  const SkeletonList({super.key, this.count = 4, this.padding = const EdgeInsets.all(10)});

  @override
  Widget build(BuildContext context) => Skeleton(
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: const SkeletonTile()),
            ],
          ),
        ),
      );
}

/// Placeholder shaped like a form: labelled fields and a button.
class SkeletonForm extends StatelessWidget {
  final int fields;

  const SkeletonForm({super.key, this.fields = 4});

  @override
  Widget build(BuildContext context) => Skeleton(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < fields; i++) ...const [
                SkeletonBox(width: 90, height: 10),
                SizedBox(height: 8),
                SkeletonBox(height: 44, radius: 10),
                SizedBox(height: 18),
              ],
              const SkeletonBox(height: 46, radius: 12),
            ],
          ),
        ),
      );
}
