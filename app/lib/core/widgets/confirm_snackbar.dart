import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_typography.dart';

class ConfirmSnackbar {
  ConfirmSnackbar._();

  static void show(
    BuildContext context, {
    required String message,
    required VoidCallback onUndo,
    String undoLabel = 'UNDO',
    Duration duration = const Duration(seconds: 5),
  }) {
    showWithMessenger(
      ScaffoldMessenger.of(context),
      context.colors,
      message: message,
      onUndo: onUndo,
      undoLabel: undoLabel,
      duration: duration,
    );
  }

  static void info(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) {
    showWithMessenger(
      ScaffoldMessenger.of(context),
      context.colors,
      message: message,
      duration: duration,
    );
  }

  static void success(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) {
    showWithMessenger(
      ScaffoldMessenger.of(context),
      context.colors,
      message: message,
      isSuccess: true,
      duration: duration,
    );
  }

  static void error(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
  }) {
    showWithMessenger(
      ScaffoldMessenger.of(context),
      context.colors,
      message: message,
      isError: true,
      duration: duration,
    );
  }

  static void showWithMessenger(
    ScaffoldMessengerState messenger,
    AppColors colors, {
    required String message,
    VoidCallback? onUndo,
    String undoLabel = 'UNDO',
    Duration duration = const Duration(seconds: 3),
    bool isError = false,
    bool isSuccess = false,
  }) {
    final bgColor = isError
        ? colors.danger
        : (isSuccess ? colors.success : colors.primary);
    final fgColor = colors.primaryFg;

    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: AppTypography.bodyMedium.copyWith(
            color: fgColor,
            fontWeight: FontWeight.w500,
          ),
        ),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        duration: duration,
        action: onUndo == null
            ? null
            : SnackBarAction(
                label: undoLabel,
                textColor: colors.accent,
                onPressed: onUndo,
              ),
      ),
    );
  }
}
