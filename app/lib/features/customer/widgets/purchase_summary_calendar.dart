import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import 'financial_summary_block.dart';

/// Original GitHub-style monthly contribution calendar + monthly events list
/// for the Customer Profile's "Purchases" summary view.
class PurchaseSummaryCalendar extends StatefulWidget {
  const PurchaseSummaryCalendar({
    super.key,
    required this.groupedSales,
    required this.onDayTap,
  });

  final List<GroupedSales> groupedSales;
  final void Function(GroupedSales grouped) onDayTap;

  @override
  State<PurchaseSummaryCalendar> createState() =>
      _PurchaseSummaryCalendarState();
}

class _PurchaseSummaryCalendarState extends State<PurchaseSummaryCalendar> {
  late int _selectedYear;
  late int _selectedMonth;
  late final ScrollController _monthScrollController;

  late List<int> _years;
  late Map<DateTime, GroupedSales> _salesMap;
  late List<GroupedSales> _monthEvents;
  int _monthTotal = 0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _monthScrollController = ScrollController();
    _recomputeCache();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _monthScrollController.hasClients) {
        final targetOffset = (now.month - 1) * 35.0;
        final maxScroll = _monthScrollController.position.maxScrollExtent;
        _monthScrollController.jumpTo(targetOffset.clamp(0.0, maxScroll));
      }
    });
  }

  @override
  void didUpdateWidget(covariant PurchaseSummaryCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.groupedSales != widget.groupedSales) {
      _recomputeCache();
    }
  }

  void _recomputeCache() {
    final currentYear = DateTime.now().year;
    final yearsSet = <int>{currentYear, _selectedYear};
    final map = <DateTime, GroupedSales>{};
    for (final g in widget.groupedSales) {
      yearsSet.add(g.date.year);
      map[DateTime(g.date.year, g.date.month, g.date.day)] = g;
    }
    for (int i = 0; i < 5; i++) {
      yearsSet.add(currentYear - i);
    }
    _years = yearsSet.toList()..sort((a, b) => b.compareTo(a));
    _salesMap = map;
    _recomputeMonthEvents();
  }

  void _recomputeMonthEvents() {
    final events = widget.groupedSales
        .where(
            (g) => g.date.year == _selectedYear && g.date.month == _selectedMonth)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    _monthEvents = events;
    _monthTotal = events.fold<int>(
      0,
      (sum, g) => sum + g.sales.fold<int>(0, (s, e) => s + e.total),
    );
  }

  void _openMonthlyEventsSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MonthlyEventsSheet(
        monthLabel: DateFormat('MMMM yyyy')
            .format(DateTime(_selectedYear, _selectedMonth, 1)),
        monthEvents: _monthEvents,
        monthTotal: _monthTotal,
        onDayTap: widget.onDayTap,
      ),
    );
  }

  @override
  void dispose() {
    _monthScrollController.dispose();
    super.dispose();
  }

  Widget _buildLegendItem(
    Color color,
    String label,
    AppColors colors, {
    Color? borderColor,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
            border: borderColor != null
                ? Border.all(color: borderColor, width: 0.75)
                : null,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTypography.labelSmall.copyWith(
            color: colors.foreground,
            fontSize: 7.5,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildWeekdayLabel(String text, AppColors colors) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: AppTypography.labelSmall.copyWith(
          color: colors.mutedFg,
          fontSize: 7.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    if (widget.groupedSales.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.surface.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: colors.border.withValues(alpha: 0.3)),
        ),
        child: Text(
          'No purchases recorded yet.',
          style: AppTypography.bodyMedium.copyWith(color: colors.mutedFg),
        ),
      );
    }

    final years = _years;
    final salesMap = _salesMap;
    final monthEvents = _monthEvents;

    final firstOfMonth = DateTime(_selectedYear, _selectedMonth, 1);
    final startMonday =
        firstOfMonth.subtract(Duration(days: firstOfMonth.weekday - 1));
    final lastOfMonth = DateTime(_selectedYear, _selectedMonth + 1, 0);
    final totalDaysSpan = lastOfMonth.difference(startMonday).inDays + 1;
    final numWeeks = (totalDaysSpan / 7.0).ceil();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 52,
              height: 170,
              child: ListView.builder(
                controller: _monthScrollController,
                primary: false,
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.zero,
                itemCount: 12,
                itemBuilder: (context, index) {
                  final month = index + 1;
                  final monthName = DateFormat('MMM')
                      .format(DateTime(_selectedYear, month, 1));
                  final isSelected = month == _selectedMonth;
                  final isLast = index == 11;

                  return Padding(
                    padding: EdgeInsets.only(bottom: isLast ? 0 : 5.0),
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _selectedMonth = month;
                        _recomputeMonthEvents();
                      }),
                      child: Container(
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? colors.primary.withValues(alpha: 0.15)
                              : colors.surface,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isSelected
                                ? colors.primary
                                : colors.border.withValues(alpha: 0.8),
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: Text(
                          monthName,
                          style: AppTypography.labelSmall.copyWith(
                            color:
                                isSelected ? colors.primary : colors.foreground,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontSize: 8.5,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Activity Calendar',
                        style: AppTypography.labelSmall
                            .copyWith(color: colors.mutedFg, fontSize: 8),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: colors.border.withValues(alpha: 0.4)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _selectedYear,
                            isDense: true,
                            borderRadius: BorderRadius.circular(12),
                            elevation: 4,
                            icon: Icon(Icons.arrow_drop_down,
                                color: colors.primary, size: 14),
                            style: AppTypography.labelSmall.copyWith(
                              color: colors.foreground,
                              fontWeight: FontWeight.bold,
                              fontSize: 8.5,
                            ),
                            dropdownColor: colors.surface,
                            onChanged: (year) {
                              if (year != null) {
                                setState(() {
                                  _selectedYear = year;
                                  final targetMonth =
                                      year == DateTime.now().year
                                          ? DateTime.now().month
                                          : 1;
                                  _selectedMonth = targetMonth;
                                  _recomputeMonthEvents();
                                  if (_monthScrollController.hasClients) {
                                    final targetOffset =
                                        (targetMonth - 1) * 35.0;
                                    final maxScroll = _monthScrollController
                                        .position.maxScrollExtent;
                                    _monthScrollController.jumpTo(
                                        targetOffset.clamp(0.0, maxScroll));
                                  }
                                });
                              }
                            },
                            items: years
                                .map((year) => DropdownMenuItem<int>(
                                      value: year,
                                      child: Text('$year'),
                                    ))
                                .toList(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: colors.border.withValues(alpha: 0.9),
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: List.generate(7, (rowIdx) {
                            const labels = {
                              0: 'Mon',
                              2: 'Wed',
                              4: 'Fri',
                              6: 'Sun',
                            };
                            final label = labels[rowIdx];
                            return SizedBox(
                              height: 16,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: label != null
                                    ? _buildWeekdayLabel(label, colors)
                                    : null,
                              ),
                            );
                          }),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Center(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: Row(
                              children: List.generate(numWeeks, (weekIdx) {
                                final columnMonday = startMonday
                                    .add(Duration(days: weekIdx * 7));
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 2.0),
                                  child: Column(
                                    children: List.generate(7, (dayIdx) {
                                      final cellDate = columnMonday
                                          .add(Duration(days: dayIdx));
                                      if (cellDate.month != _selectedMonth) {
                                        return Container(
                                            width: 12,
                                            height: 12,
                                            margin: const EdgeInsets.all(2));
                                      }

                                      final daySales = salesMap[cellDate];
                                      if (daySales == null) {
                                        return Container(
                                          width: 12,
                                          height: 12,
                                          margin: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            color: colors.muted
                                                .withValues(alpha: 0.6),
                                            borderRadius:
                                                BorderRadius.circular(2),
                                            border: Border.all(
                                              color: colors.border
                                                  .withValues(alpha: 0.8),
                                              width: 0.75,
                                            ),
                                          ),
                                        );
                                      }

                                      final hasReady = daySales.sales.any((s) =>
                                          s.saleType.toUpperCase() == 'READY' &&
                                          s.items.any(
                                              (it) => it.status != 'returned'));
                                      final hasCredit = daySales.sales.any((s) =>
                                          s.saleType.toUpperCase() ==
                                              'CREDIT' &&
                                          s.items.any(
                                              (it) => it.status != 'returned'));
                                      final hasLend = daySales.sales.any((s) =>
                                          s.saleType.toUpperCase() == 'LEND');
                                      final hasReturned = daySales.sales.any(
                                          (s) => s.items.any(
                                              (it) => it.status == 'returned'));

                                      final List<Color> activeColors = [];
                                      if (hasReady) {
                                        activeColors.add(colors.success);
                                      }
                                      if (hasCredit) {
                                        activeColors.add(colors.danger);
                                      }
                                      if (hasLend) {
                                        activeColors.add(Colors.orange);
                                      }
                                      if (hasReturned) {
                                        activeColors
                                            .add(const Color(0xFFFDE047));
                                      }
                                      if (activeColors.isEmpty) {
                                        activeColors.add(colors.success);
                                      }

                                      return GestureDetector(
                                        onTap: () => widget.onDayTap(daySales),
                                        child: Container(
                                          width: 12,
                                          height: 12,
                                          margin: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(2),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: Row(
                                            children: activeColors
                                                .map((c) => Expanded(
                                                    child: Container(color: c)))
                                                .toList(),
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                                );
                              }),
                            ),
                          ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            _buildLegendItem(colors.success, 'Ready Sale', colors),
            _buildLegendItem(colors.danger, 'Credit Sale', colors),
            _buildLegendItem(Colors.orange, 'Lend', colors),
            _buildLegendItem(const Color(0xFFFDE047), 'Return', colors),
            _buildLegendItem(
              colors.muted.withValues(alpha: 0.6),
              'No Sale',
              colors,
              borderColor: colors.border.withValues(alpha: 0.8),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Monthly Events (${monthEvents.length})',
              style: AppTypography.labelSmall.copyWith(
                color: colors.foreground,
                fontWeight: FontWeight.bold,
                fontSize: 8.5,
              ),
            ),
            if (monthEvents.isNotEmpty)
              Text(
                'Total ${rupees(_monthTotal)}',
                style: AppTypography.labelSmall.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 9,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (monthEvents.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.surface.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: colors.border.withValues(alpha: 0.2)),
            ),
            child: Text(
              'No sales recorded in this month.',
              style: AppTypography.bodySmall.copyWith(color: colors.mutedFg),
            ),
          )
        else ...[
          for (final grouped in monthEvents.take(3))
            _MonthEventTile(
              grouped: grouped,
              onTap: () => widget.onDayTap(grouped),
            ),
          if (monthEvents.length > 3)
            Center(
              child: TextButton.icon(
                onPressed: _openMonthlyEventsSheet,
                style: TextButton.styleFrom(
                  foregroundColor: colors.primary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.list_alt_rounded, size: 15),
                label: Text(
                  'View all (${monthEvents.length})',
                  style: AppTypography.labelSmall.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _EventBadge extends StatelessWidget {
  const _EventBadge({
    required this.label,
    required this.color,
    this.textColor,
  });

  final String label;
  final Color color;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 0.75),
      ),
      child: Text(
        label,
        style: AppTypography.labelSmall.copyWith(
          color: textColor ?? color,
          fontSize: 8,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _MonthEventTile extends StatelessWidget {
  const _MonthEventTile({
    required this.grouped,
    required this.onTap,
  });

  final GroupedSales grouped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasReady = grouped.sales.any((s) =>
        s.saleType.toUpperCase() == 'READY' &&
        s.items.any((it) => it.status != 'returned'));
    final hasCredit = grouped.sales.any((s) =>
        s.saleType.toUpperCase() == 'CREDIT' &&
        s.items.any((it) => it.status != 'returned'));
    final hasLend =
        grouped.sales.any((s) => s.saleType.toUpperCase() == 'LEND');
    final hasReturned =
        grouped.sales.any((s) => s.items.any((it) => it.status == 'returned'));

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(8),
          border:
              Border.all(color: colors.border.withValues(alpha: 0.7), width: 1),
        ),
        child: Row(
          children: [
            Text(
              DateFormat('dd MMM').format(grouped.date),
              style: AppTypography.labelSmall.copyWith(
                color: colors.foreground,
                fontWeight: FontWeight.w800,
                fontSize: 9.5,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              height: 12,
              width: 1,
              color: colors.border.withValues(alpha: 0.7),
            ),
            const SizedBox(width: 8),
            if (hasReady) _EventBadge(label: 'Ready', color: colors.success),
            if (hasCredit) ...[
              if (hasReady) const SizedBox(width: 4),
              _EventBadge(label: 'Credit', color: colors.danger),
            ],
            if (hasLend) ...[
              if (hasReady || hasCredit) const SizedBox(width: 4),
              const _EventBadge(label: 'Lend', color: Colors.orange),
            ],
            if (hasReturned) ...[
              if (hasReady || hasCredit || hasLend) const SizedBox(width: 4),
              const _EventBadge(
                label: 'Return',
                color: Color(0xFFFDE047),
                textColor: Color(0xFF854D0E),
              ),
            ],
            const Spacer(),
            Text(
              rupees(grouped.sales.fold<int>(0, (sum, s) => sum + s.total)),
              style: AppTypography.labelMedium.copyWith(
                color: colors.foreground,
                fontWeight: FontWeight.bold,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthlyEventsSheet extends StatefulWidget {
  const _MonthlyEventsSheet({
    required this.monthLabel,
    required this.monthEvents,
    required this.monthTotal,
    required this.onDayTap,
  });

  final String monthLabel;
  final List<GroupedSales> monthEvents;
  final int monthTotal;
  final void Function(GroupedSales grouped) onDayTap;

  @override
  State<_MonthlyEventsSheet> createState() => _MonthlyEventsSheetState();
}

class _MonthlyEventsSheetState extends State<_MonthlyEventsSheet> {
  String _filter = 'All';

  List<GroupedSales> get _filteredEvents {
    if (_filter == 'All') return widget.monthEvents;
    return widget.monthEvents.where((g) {
      switch (_filter) {
        case 'Ready':
          return g.sales.any((s) =>
              s.saleType.toUpperCase() == 'READY' &&
              s.items.any((it) => it.status != 'returned'));
        case 'Credit':
          return g.sales.any((s) =>
              s.saleType.toUpperCase() == 'CREDIT' &&
              s.items.any((it) => it.status != 'returned'));
        case 'Lend':
          return g.sales.any((s) => s.saleType.toUpperCase() == 'LEND');
        case 'Return':
          return g.sales
              .any((s) => s.items.any((it) => it.status == 'returned'));
        default:
          return true;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final filtered = _filteredEvents;

    return Material(
      color: colors.background,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.monthLabel,
                          style: AppTypography.titleLarge.copyWith(
                            color: colors.foreground,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${widget.monthEvents.length} active days · Total ${rupees(widget.monthTotal)}',
                          style: AppTypography.labelSmall.copyWith(
                            color: colors.mutedFg,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      color: colors.mutedFg,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final chip in const [
                        'All',
                        'Ready',
                        'Credit',
                        'Lend',
                        'Return',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(chip),
                            selected: _filter == chip,
                            onSelected: (_) => setState(() => _filter = chip),
                            labelStyle: AppTypography.labelSmall.copyWith(
                              color: _filter == chip
                                  ? colors.primary
                                  : colors.mutedFg,
                              fontWeight: FontWeight.w700,
                            ),
                            selectedColor:
                                colors.primary.withValues(alpha: 0.12),
                            backgroundColor: colors.surface,
                            side: BorderSide(
                              color: _filter == chip
                                  ? colors.primary
                                  : colors.border,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Text(
                            'No $_filter events in ${widget.monthLabel}.',
                            style: AppTypography.bodySmall
                                .copyWith(color: colors.mutedFg),
                          ),
                        )
                      : ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (_, idx) {
                            final grouped = filtered[idx];
                            return _MonthEventTile(
                              grouped: grouped,
                              onTap: () {
                                Navigator.of(context).pop();
                                widget.onDayTap(grouped);
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
