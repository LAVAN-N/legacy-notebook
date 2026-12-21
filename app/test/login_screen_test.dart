import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legacy_notebook/core/theme/app_theme.dart';
import 'package:legacy_notebook/features/auth/login_screen.dart';

void main() {
  Widget buildTestApp() {
    return ProviderScope(
      child: MaterialApp(
        theme: AppTheme.light,
        home: const LoginScreen(),
      ),
    );
  }

  testWidgets('LoginScreen renders email/password fields and sign up link', (tester) async {
    await tester.pumpWidget(buildTestApp());

    expect(find.text('LEGACY NOTEBOOK'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Sign up'), findsOneWidget);
  });

  testWidgets('LoginScreen validates empty and invalid email inputs', (tester) async {
    await tester.pumpWidget(buildTestApp());

    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pump();

    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'invalid-email');
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pump();

    expect(find.text('Enter a valid email address'), findsOneWidget);
  });
}
