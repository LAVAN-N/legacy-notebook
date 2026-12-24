# Flutter embedding & Play Core split-install (not used, keep safe)
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn com.google.android.play.core.**

# Google Maps & Play Services
-keep class com.google.android.gms.maps.** { *; }
-keep class com.google.maps.android.** { *; }

# CameraX / AndroidX concurrent
-keep class androidx.camera.** { *; }
-keep class androidx.concurrent.** { *; }

# SQLite / sqflite
-keep class com.tekartik.sqflite.** { *; }

# OkHttp / Kotlin coroutines / serialization used by supabase_flutter & plugins
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**
-dontwarn org.conscrypt.**
