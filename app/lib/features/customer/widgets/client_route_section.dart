import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/compact_dropdown_form_field.dart';
import '../controllers/client_form_controller.dart';

class ClientRouteSection extends StatefulWidget {
  const ClientRouteSection({
    super.key,
    required this.state,
    required this.controller,
    required this.onAddPlace,
    required this.onAddArea,
    required this.onEditPlace,
    required this.onDeletePlace,
    required this.onEditArea,
    required this.onDeleteArea,
    required this.colors,
  });

  final NewClientFormState state;
  final NewClientController controller;
  final VoidCallback onAddPlace;
  final VoidCallback onAddArea;
  final ValueChanged<String> onEditPlace;
  final ValueChanged<String> onDeletePlace;
  final ValueChanged<String> onEditArea;
  final ValueChanged<String> onDeleteArea;
  final AppColors colors;

  @override
  State<ClientRouteSection> createState() => ClientRouteSectionState();
}

class ClientRouteSectionState extends State<ClientRouteSection> {
  @override
  Widget build(BuildContext context) {
    final weekdayNames = [
      'Sunday',
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday'
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Route Placement',
              style: AppTypography.labelLarge.copyWith(
                color: widget.colors.foreground,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Weekday Chips
            Text('Weekday *',
                style: AppTypography.labelSmall
                    .copyWith(color: widget.colors.mutedFg)),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8.0,
              runSpacing: 8.0,
              children: weekdayNames.map((day) {
                final isSelected = widget.state.selectedWeekday == day;
                final shortName = day.substring(0, 3).toUpperCase();
                return InkWell(
                  onTap: () async {
                    await widget.controller.setWeekday(
                        widget.controller.getWeekdayIdByName(day), day);
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? widget.colors.primary
                          : widget.colors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? widget.colors.primary
                            : widget.colors.border,
                        width: 1.5,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: widget.colors.primary
                                    .withValues(alpha: 0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              )
                            ]
                          : [],
                    ),
                    child: Text(
                      shortName,
                      style: AppTypography.labelSmall.copyWith(
                        color:
                            isSelected ? Colors.white : widget.colors.mutedFg,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            if (widget.state.errors.containsKey('weekday')) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                widget.state.errors['weekday']!,
                style: AppTypography.bodySmall
                    .copyWith(color: widget.colors.destructive),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),

            // Place Dropdown
            Text('Place *',
                style: AppTypography.labelSmall
                    .copyWith(color: widget.colors.mutedFg)),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: CompactDropdownFormField(
                    prefixIcon: Icons.place_outlined,
                    hintText: 'Select a place',
                    errorText: widget.state.errors['place'],
                    filled: true,
                    fillColor: widget.colors.surface,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    value: widget.state.places.any((p) => p.id == widget.state.placeId)
                        ? widget.state.placeId
                        : null,
                    colors: widget.colors,
                    items: [
                      ...widget.state.places.map(
                        (p) => CompactDropdownItem(value: p.id, label: p.name),
                      ),
                      const CompactDropdownItem(
                        value: 'add_new_place',
                        label: 'Add new place...',
                        isAction: true,
                      ),
                    ],
                    onChanged: (value) {
                      if (value == 'add_new_place') {
                        widget.onAddPlace();
                      } else if (value != null) {
                        widget.controller.setPlace(value);
                      }
                    },
                  ),
                ),
                if (widget.state.placeId.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(Icons.edit, color: widget.colors.primary, size: 20),
                    onPressed: () => widget.onEditPlace(widget.state.placeId),
                    tooltip: 'Edit Place',
                  ),
                  IconButton(
                    icon: Icon(Icons.delete, color: widget.colors.destructive, size: 20),
                    onPressed: () => widget.onDeletePlace(widget.state.placeId),
                    tooltip: 'Delete Place',
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            // Area Dropdown
            Text('Area *',
                style: AppTypography.labelSmall
                    .copyWith(color: widget.colors.mutedFg)),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: widget.state.placeId.isEmpty
                        ? () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Please select a place first'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        : null,
                    child: AbsorbPointer(
                      absorbing: widget.state.placeId.isEmpty,
                      child: CompactDropdownFormField(
                        enabled: widget.state.placeId.isNotEmpty,
                        prefixIcon: Icons.explore_outlined,
                        hintText: 'Select an area',
                        errorText: widget.state.errors['area'],
                        filled: true,
                        fillColor: widget.colors.surface,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        value: widget.state.areas.any((a) => a.id == widget.state.areaId)
                            ? widget.state.areaId
                            : null,
                        colors: widget.colors,
                        items: [
                          ...widget.state.areas.map(
                            (a) => CompactDropdownItem(value: a.id, label: a.name),
                          ),
                          const CompactDropdownItem(
                            value: 'add_new_area',
                            label: 'Add new area...',
                            isAction: true,
                          ),
                        ],
                        onChanged: (value) {
                          if (widget.state.placeId.isEmpty) return;
                          if (value == 'add_new_area') {
                            widget.onAddArea();
                          } else if (value != null) {
                            widget.controller.setArea(value);
                          }
                        },
                      ),
                  ),
                ),
              ),
              if (widget.state.areaId.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(Icons.edit, color: widget.colors.primary, size: 20),
                    onPressed: () => widget.onEditArea(widget.state.areaId),
                    tooltip: 'Edit Area',
                  ),
                  IconButton(
                    icon: Icon(Icons.delete, color: widget.colors.destructive, size: 20),
                    onPressed: () => widget.onDeleteArea(widget.state.areaId),
                    tooltip: 'Delete Area',
                  ),
                ],
              ],
            ),
            if (widget.state.errors.containsKey('area')) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                widget.state.errors['area']!,
                style: AppTypography.bodySmall
                    .copyWith(color: widget.colors.destructive),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── Customer Details Section ───────────────────────────
