import 'package:flutter/material.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';

/// Shared bottom sheet for adding a new Place or Area (merges former
/// `_AddPlaceSheet` and `_AddAreaSheet`).
class RouteNameSheet extends StatefulWidget {
  const RouteNameSheet({
    super.key,
    required this.title,
    required this.hintText,
    required this.actionLabel,
    required this.controller,
  });

  final String title;
  final String hintText;
  final String actionLabel;
  final TextEditingController controller;

  @override
  State<RouteNameSheet> createState() => _RouteNameSheetState();
}

class _RouteNameSheetState extends State<RouteNameSheet> {
  bool _isPopping = false;

  @override
  void dispose() {
    widget.controller.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.title, style: AppTypography.headlineSmall),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: widget.controller,
              decoration: InputDecoration(
                hintText: widget.hintText,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isPopping
                    ? null
                    : () {
                        if (_isPopping) return;
                        setState(() => _isPopping = true);
                        if (Navigator.canPop(context)) {
                          Navigator.pop(context, widget.controller.text);
                        }
                      },
                child: Text(widget.actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
