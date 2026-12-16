import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';

/// Streams the active Supabase auth session, starting with the cached local session
/// so offline launches still recognize previously authenticated field agents.
final authSessionProvider = StreamProvider<Session?>((ref) async* {
  if (SupabaseConfig.url.isEmpty || SupabaseConfig.anonKey.isEmpty) {
    yield null;
    return;
  }

  final auth = Supabase.instance.client.auth;
  yield auth.currentSession;
  yield* auth.onAuthStateChange.map((event) => event.session);
});

class AuthUiState {
  final bool isLoading;
  final String? errorMessage;

  const AuthUiState({
    this.isLoading = false,
    this.errorMessage,
  });

  AuthUiState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthUiState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthController extends StateNotifier<AuthUiState> {
  AuthController() : super(const AuthUiState());

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    if (state.isLoading) return false;

    if (SupabaseConfig.url.isEmpty || SupabaseConfig.anonKey.isEmpty) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Supabase is not configured in this build.',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      if (mounted) {
        state = state.copyWith(isLoading: false, clearError: true);
      }
      return true;
    } on AuthException catch (e) {
      if (mounted) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: _friendlyAuthError(e.message),
        );
      }
      return false;
    } catch (_) {
      if (mounted) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Unable to sign in. Check your internet connection and try again.',
        );
      }
      return false;
    }
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  Future<void> signOut() async {
    if (SupabaseConfig.url.isEmpty || SupabaseConfig.anonKey.isEmpty) return;
    await Supabase.instance.client.auth.signOut();
  }

  String _friendlyAuthError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Invalid email or password.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email is not confirmed. Contact your administrator.';
    }
    return raw;
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthUiState>((ref) {
  return AuthController();
});
