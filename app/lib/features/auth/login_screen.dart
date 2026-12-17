import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/router/routes.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/custom_visual_loader.dart';
import '../../core/widgets/ln_brand_mark.dart';
import 'auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  static const _heroBg = Color(0xFF0A2E2B);
  static const _heroGlow = Color(0xFF0F5D6B);
  static const _ivory = Color(0xFFF8F5EE);
  static const _green = Color(0xFF1F8A5B);
  static const _brass = Color(0xFFF2C88C);

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    await ref.read(authControllerProvider.notifier).signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final authState = ref.watch(authControllerProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final heroLogoWidth = (screenWidth * 0.34).clamp(124.0, 168.0);
    final heroLogoHeight = heroLogoWidth * 0.84;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: _heroBg,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final heroHeight = (constraints.maxHeight * 0.46).clamp(220.0, 420.0);
            final sheetMinHeight = (constraints.maxHeight - heroHeight).clamp(0.0, double.infinity);
            final sheetInnerMinHeight =
                (sheetMinHeight - (AppSpacing.xl + 4) - (AppSpacing.md + bottomInset))
                    .clamp(0.0, double.infinity);

            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // S4-G Top Archival Hero with Brass Rule & Tagline
                  Container(
                    height: heroHeight,
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, 0.1),
                        radius: 0.85,
                        colors: [
                          _heroGlow.withValues(alpha: 0.45),
                          _heroBg,
                        ],
                      ),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xxl,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            LnBrandMark(
                              width: heroLogoWidth,
                              height: heroLogoHeight,
                              lColor: _ivory,
                              nColor: _green,
                              dotColor: _brass,
                            ),
                            const SizedBox(height: AppSpacing.md + 2),
                            Text(
                              'LEGACY NOTEBOOK',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 2.8,
                                color: _ivory.withValues(alpha: 0.78),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Container(
                              width: 32,
                              height: 1.5,
                              decoration: BoxDecoration(
                                color: _brass.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Field Credit & Appliance Sales',
                              style: AppTypography.bodySmall.copyWith(
                                color: _ivory.withValues(alpha: 0.60),
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // S4-G + R1 Rounded Warm-Paper Form Sheet with Straddling ₹ Seal
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.topCenter,
                    children: [
                      Container(
                        constraints: BoxConstraints(minHeight: sheetMinHeight),
                        decoration: BoxDecoration(
                          color: colors.background,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(28),
                          ),
                        ),
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.xxl,
                          AppSpacing.xl + 4,
                          AppSpacing.xxl,
                          AppSpacing.md + bottomInset,
                        ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 420,
                          minHeight: sheetInnerMinHeight,
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'Sign in',
                                    style: AppTypography.headlineLarge.copyWith(
                                      color: colors.foreground,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    'Enter your account credentials',
                                    style: AppTypography.bodyMedium.copyWith(
                                      color: colors.mutedFg,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.lg),

                                  if (authState.errorMessage != null) ...[
                                    Container(
                                      padding: const EdgeInsets.all(AppSpacing.md),
                                      decoration: BoxDecoration(
                                        color: colors.danger.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: colors.danger.withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.error_outline_rounded,
                                            color: colors.danger,
                                            size: 20,
                                          ),
                                          const SizedBox(width: AppSpacing.sm),
                                          Expanded(
                                            child: Text(
                                              authState.errorMessage!,
                                              style: AppTypography.bodySmall.copyWith(
                                                color: colors.danger,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                  ],

                                  Text(
                                    'Email',
                                    style: AppTypography.labelLarge.copyWith(
                                      color: colors.mutedFg,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs + 2),
                                  TextFormField(
                                    controller: _emailController,
                                    enabled: !authState.isLoading,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const [AutofillHints.email],
                                    decoration: InputDecoration(
                                      hintText: 'agent@legacynotebook.in',
                                      prefixIcon: Icon(
                                        Icons.email_outlined,
                                        color: colors.primary,
                                      ),
                                      filled: true,
                                      fillColor: colors.surface,
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(color: colors.border),
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onChanged: (_) => ref
                                        .read(authControllerProvider.notifier)
                                        .clearError(),
                                    validator: (value) {
                                      final trimmed = value?.trim() ?? '';
                                      if (trimmed.isEmpty) {
                                        return 'Email is required';
                                      }
                                      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                          .hasMatch(trimmed)) {
                                        return 'Enter a valid email address';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.md),

                                  Text(
                                    'Password',
                                    style: AppTypography.labelLarge.copyWith(
                                      color: colors.mutedFg,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs + 2),
                                  TextFormField(
                                    controller: _passwordController,
                                    enabled: !authState.isLoading,
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.done,
                                    autofillHints: const [AutofillHints.password],
                                    decoration: InputDecoration(
                                      hintText: '••••••••',
                                      prefixIcon: Icon(
                                        Icons.lock_outline_rounded,
                                        color: colors.primary,
                                      ),
                                      suffixIcon: IconButton(
                                        onPressed: () {
                                          setState(() =>
                                              _obscurePassword = !_obscurePassword);
                                        },
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          color: colors.mutedFg,
                                        ),
                                      ),
                                      filled: true,
                                      fillColor: colors.surface,
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(color: colors.border),
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onChanged: (_) => ref
                                        .read(authControllerProvider.notifier)
                                        .clearError(),
                                    onFieldSubmitted: (_) => _submit(),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Password is required';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                              ),

                              Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: AppSpacing.lg),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        gradient: LinearGradient(
                                          colors: [
                                            colors.primary,
                                            _heroBg,
                                          ],
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: colors.primary.withValues(alpha: 0.26),
                                            blurRadius: 14,
                                            offset: const Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          shadowColor: Colors.transparent,
                                          foregroundColor: colors.primaryFg,
                                          disabledBackgroundColor: Colors.transparent,
                                          disabledForegroundColor: colors.primaryFg.withValues(alpha: 0.7),
                                          minimumSize: const Size.fromHeight(52),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                        ),
                                        onPressed:
                                            authState.isLoading ? null : _submit,
                                        child: authState.isLoading
                                            ? WaveDotLoader(
                                                color: colors.primaryFg,
                                                dotSize: 7,
                                                spacing: 5,
                                              )
                                            : Row(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    'Sign In',
                                                    style: AppTypography.titleMedium.copyWith(
                                                      color: colors.primaryFg,
                                                      fontWeight: FontWeight.w600,
                                                      fontSize: 15,
                                                      letterSpacing: 0.3,
                                                    ),
                                                  ),
                                                  const SizedBox(width: AppSpacing.sm),
                                                  const Icon(
                                                    Icons.arrow_forward_rounded,
                                                    size: 18,
                                                    color: _brass,
                                                  ),
                                                ],
                                              ),
                                      ),
                                    ),
                                  ),

                                  Padding(
                                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          "Don't have an account?",
                                          style: AppTypography.bodySmall.copyWith(
                                            color: colors.mutedFg,
                                          ),
                                        ),
                                        TextButton(
                                          style: TextButton.styleFrom(
                                            visualDensity: VisualDensity.compact,
                                          ),
                                          onPressed: authState.isLoading
                                              ? null
                                              : () => context.push(Routes.signup),
                                          child: Text(
                                            'Sign up',
                                            style: AppTypography.labelLarge.copyWith(
                                              color: colors.primary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                      Positioned(
                        top: -17,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: _brass,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colors.background,
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _heroBg.withValues(alpha: 0.22),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '₹',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: _heroBg,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
