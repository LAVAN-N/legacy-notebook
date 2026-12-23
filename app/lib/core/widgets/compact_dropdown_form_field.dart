import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Item displayed inside a [CompactDropdownFormField].
class CompactDropdownItem {
  const CompactDropdownItem({
    required this.value,
    required this.label,
    this.isAction = false,
  });

  final String value;
  final String label;
  final bool isAction;
}

/// Form field backed by a compact anchored [PopupMenuButton] instead of
/// Flutter's full-width [DropdownButtonFormField] overlay.
class CompactDropdownFormField extends StatelessWidget {
  const CompactDropdownFormField({
    super.key,
    required this.prefixIcon,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.colors,
    this.labelText,
    this.hintText,
    this.errorText,
    this.enabled = true,
    this.filled = false,
    this.fillColor,
    this.contentPadding,
    this.validator,
    this.decoration,
  });

  final IconData prefixIcon;
  final String? value;
  final List<CompactDropdownItem> items;
  final ValueChanged<String?> onChanged;
  final AppColors colors;
  final String? labelText;
  final String? hintText;
  final String? errorText;
  final bool enabled;
  final bool filled;
  final Color? fillColor;
  final EdgeInsetsGeometry? contentPadding;
  final FormFieldValidator<String>? validator;
  final InputDecoration? decoration;

  @override
  Widget build(BuildContext context) {
    final selectedLabel = items
        .where((item) => !item.isAction && item.value == value)
        .map((item) => item.label)
        .firstOrNull;

    return FormField<String>(
      key: ValueKey('compact_dd_${value ?? ''}'),
      initialValue: value,
      validator: (_) => validator?.call(value),
      builder: (field) {
        final effectiveError = errorText ?? field.errorText;
        final effectiveDecoration = (decoration ??
                InputDecoration(
                  labelText: labelText,
                  hintText: hintText,
                  hintStyle: TextStyle(color: colors.mutedFg, fontSize: 14),
                  isDense: true,
                  filled: filled,
                  fillColor: fillColor,
                  contentPadding: contentPadding,
                  prefixIcon: Icon(prefixIcon, color: colors.primary),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.border, width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.primary, width: 2),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        BorderSide(color: colors.destructive, width: 1.5),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        BorderSide(color: colors.destructive, width: 2),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ))
            .copyWith(
          errorText: effectiveError,
          suffixIcon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: colors.mutedFg,
          ),
        );

        return PopupMenuButton<String>(
          tooltip: '',
          enabled: enabled && items.isNotEmpty,
          position: PopupMenuPosition.under,
          offset: const Offset(0, 4),
          color: colors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 6,
          constraints: const BoxConstraints(
            minWidth: 160,
            maxWidth: 240,
            maxHeight: 260,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.border.withValues(alpha: 0.5)),
          ),
          onSelected: (selected) {
            final isAction =
                items.any((item) => item.value == selected && item.isAction);
            if (!isAction) {
              field.didChange(selected);
            }
            onChanged(selected);
          },
          itemBuilder: (_) => [
            for (final item in items)
              PopupMenuItem<String>(
                value: item.value,
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.isAction) ...[
                      Icon(
                        Icons.add_circle_outline,
                        size: 16,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: item.isAction || item.value == value
                              ? colors.primary
                              : colors.foreground,
                          fontWeight: item.isAction || item.value == value
                              ? FontWeight.w700
                              : FontWeight.w500,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    if (!item.isAction && item.value == value) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: colors.primary,
                      ),
                    ],
                  ],
                ),
              ),
          ],
          child: InputDecorator(
            isEmpty: selectedLabel == null,
            decoration: effectiveDecoration,
            child: Text(
              selectedLabel ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.foreground,
                fontSize: 14,
              ),
            ),
          ),
        );
      },
    );
  }
}
