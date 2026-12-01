import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';

/// Hour / minute / AM-PM wheels in a dialog centred on the screen.
/// Returns `"HH:mm"` in 24-hour format.
Future<String?> showWheelTimePicker({
  required BuildContext context,
  String? initialTime,
}) async {
  int hour12 = 9;
  int minute = 41;
  int isPm = 0; // 0 = AM, 1 = PM

  if (initialTime != null && initialTime.contains(':')) {
    final parts = initialTime.split(':');
    final h24 = int.tryParse(parts[0]) ?? 9;
    final m = int.tryParse(parts[1]) ?? 0;
    minute = m.clamp(0, 59);
    isPm = h24 >= 12 ? 1 : 0;
    final mod12 = h24 % 12;
    hour12 = mod12 == 0 ? 12 : mod12;
  }

  final hourController =
      FixedExtentScrollController(initialItem: hour12 - 1);
  final minuteController = FixedExtentScrollController(initialItem: minute);
  final periodController = FixedExtentScrollController(initialItem: isPm);

  const periods = ['AM', 'PM'];

  final picked = await showDialog<String>(
    context: context,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          const itemExtent = 40.0;

          return Dialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        child: const Text('Cancel'),
                      ),
                      const Expanded(
                        child: Text(
                          'Select Time',
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          final selectedH12 = hourController.selectedItem + 1;
                          final selectedMin = minuteController.selectedItem;
                          final selectedPm = periodController.selectedItem == 1;

                          int h24 = selectedH12 % 12;
                          if (selectedPm) h24 += 12;

                          final hh = h24.toString().padLeft(2, '0');
                          final mm = selectedMin.toString().padLeft(2, '0');
                          Navigator.pop(sheetContext, '$hh:$mm');
                        },
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                SizedBox(
                  height: 210,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        height: itemExtent,
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: AppColors.soft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: _WheelColumn(
                              controller: hourController,
                              itemCount: 12,
                              itemExtent: itemExtent,
                              onSelectedItemChanged: (_) =>
                                  setModalState(() {}),
                              labelBuilder: (i) => '${i + 1}',
                            ),
                          ),
                          Expanded(
                            child: _WheelColumn(
                              controller: minuteController,
                              itemCount: 60,
                              itemExtent: itemExtent,
                              onSelectedItemChanged: (_) =>
                                  setModalState(() {}),
                              labelBuilder: (i) =>
                                  i.toString().padLeft(2, '0'),
                            ),
                          ),
                          Expanded(
                            child: _WheelColumn(
                              controller: periodController,
                              itemCount: periods.length,
                              itemExtent: itemExtent,
                              onSelectedItemChanged: (_) =>
                                  setModalState(() {}),
                              labelBuilder: (i) => periods[i],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          );
        },
      );
    },
  );

  hourController.dispose();
  minuteController.dispose();
  periodController.dispose();
  return picked;
}

class _WheelColumn extends StatelessWidget {
  final FixedExtentScrollController controller;
  final int itemCount;
  final double itemExtent;
  final ValueChanged<int> onSelectedItemChanged;
  final String Function(int index) labelBuilder;

  const _WheelColumn({
    required this.controller,
    required this.itemCount,
    required this.itemExtent,
    required this.onSelectedItemChanged,
    required this.labelBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: itemExtent,
      perspective: 0.003,
      diameterRatio: 1.4,
      physics: const FixedExtentScrollPhysics(),
      onSelectedItemChanged: onSelectedItemChanged,
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: itemCount,
        builder: (context, index) {
          final isSelected =
              controller.hasClients && controller.selectedItem == index;
          return Center(
            child: Text(
              labelBuilder(index),
              style: TextStyle(
                fontSize: isSelected ? 20 : 16,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected
                    ? AppColors.accent
                    : const Color(0xFF9CA3AF),
              ),
            ),
          );
        },
      ),
    );
  }
}