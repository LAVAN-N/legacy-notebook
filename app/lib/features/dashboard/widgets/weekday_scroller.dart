import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_typography.dart';

class WeekdayScroller extends StatelessWidget {
  const WeekdayScroller({
    super.key,
    required this.selectedDay,
    required this.onTapDay,
  });

  final String selectedDay;
  final ValueChanged<String> onTapDay;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

    return SizedBox(
      height: 44,
      child: Row(
        children: [
          for (int i = 0; i < weekdays.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Semantics(
                selected: weekdays[i] == selectedDay,
                label: 'Weekday tab ${weekdays[i]}',
                child: InkWell(
                  onTap: () => onTapDay(weekdays[i]),
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  child: Container(
                    decoration: BoxDecoration(
                      color: weekdays[i] == selectedDay
                          ? colors.primary
                          : colors.muted,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      weekdays[i].substring(0, 3),
                      maxLines: 1,
                      style: AppTypography.labelSmall.copyWith(
                        color: weekdays[i] == selectedDay
                            ? Colors.white
                            : colors.mutedFg,
                        fontWeight: weekdays[i] == selectedDay
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
