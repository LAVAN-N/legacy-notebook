import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'core/config/supabase_config.dart';
import 'core/services/crash_logger.dart';
import 'app.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      GoogleFonts.config.allowRuntimeFetching = false;

      // Persist Flutter framework errors to local SQLite for remote sync.
      final defaultFlutterErrorHandler = FlutterError.onError;
      FlutterError.onError = (FlutterErrorDetails details) {
        if (defaultFlutterErrorHandler != null) {
          defaultFlutterErrorHandler(details);
        } else {
          FlutterError.presentError(details);
        }
        unawaited(
          CrashLogger.instance.recordError(
            details.exception,
            details.stack,
            source: 'flutter_error',
            severity: 'ERROR',
            context: {
              if (details.library != null) 'library': details.library,
              if (details.context != null)
                'flutter_context': details.context.toString(),
            },
          ),
        );
      };

      // Persist uncaught platform/engine errors.
      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        unawaited(
          CrashLogger.instance.recordError(
            error,
            stack,
            source: 'platform_error',
            severity: 'FATAL',
          ),
        );
        return true;
      };

      // Enable modern renderer for Google Maps on Android without blocking first frame
      final GoogleMapsFlutterPlatform mapsImplementation =
          GoogleMapsFlutterPlatform.instance;
      if (mapsImplementation is GoogleMapsFlutterAndroid) {
        mapsImplementation.useAndroidViewSurface = false;
        mapsImplementation
            .initializeWithRenderer(AndroidMapRenderer.latest)
            .catchError((_) => AndroidMapRenderer.latest);
      }

      // Initialize Supabase
      await Supabase.initialize(
        url: SupabaseConfig.url,
        // ignore: deprecated_member_use
        anonKey: SupabaseConfig.anonKey,
      );

      // Enable edge-to-edge system overlays globally across all screens
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ));

      runApp(
        const ProviderScope(
          child: App(),
        ),
      );
    },
    (Object error, StackTrace stack) {
      unawaited(
        CrashLogger.instance.recordError(
          error,
          stack,
          source: 'zone_error',
          severity: 'FATAL',
        ),
      );
    },
  );
}
