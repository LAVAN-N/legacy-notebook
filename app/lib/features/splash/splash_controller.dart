import 'dart:async';
import 'package:flutter_riverpod/legacy.dart';

/// State for the splash screen visibility
class SplashState {
  final bool isSplashVisible;

  const SplashState({required this.isSplashVisible});

  SplashState copyWith({bool? isSplashVisible}) {
    return SplashState(
      isSplashVisible: isSplashVisible ?? this.isSplashVisible,
    );
  }
}

/// Controller to manage splash screen visibility with timer triggered on mount
class SplashController extends StateNotifier<SplashState> {
  SplashController() : super(const SplashState(isSplashVisible: true));

  static const _minimumDuration = Duration(milliseconds: 2400); // 2.4s entrance and display
  static const _maximumDuration = Duration(milliseconds: 3500); // 3.5s maximum safety limit

  bool _timerStarted = false;
  Timer? _minTimer;
  Timer? _maxTimer;

  /// Start the splash display timer (called once the screen mounts)
  void startSplashTimer() {
    if (_timerStarted) return;
    _timerStarted = true;

    // Start the minimum timer
    _minTimer = Timer(_minimumDuration, _dismissSplash);

    // Safety timeout to ensure splash dismisses
    _maxTimer = Timer(_maximumDuration, _dismissSplash);
  }

  /// Dismiss splash screen
  void _dismissSplash() {
    if (!mounted) return;
    if (state.isSplashVisible) {
      state = state.copyWith(isSplashVisible: false);
    }
  }

  @override
  void dispose() {
    _minTimer?.cancel();
    _maxTimer?.cancel();
    super.dispose();
  }

  /// Force dismiss (e.g., for testing or early exit)
  void dismiss() {
    _dismissSplash();
  }
}

/// Riverpod provider for splash screen state
final splashControllerProvider = StateNotifierProvider<SplashController, SplashState>((ref) {
  return SplashController();
});
