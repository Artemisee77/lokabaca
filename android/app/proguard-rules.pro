# Keep Google ML Kit & Flutter ML Kit plugin classes intact during R8/ProGuard release builds
-keep class com.google.mlkit.** { *; }
-keep class com.google_mlkit_translation.** { *; }
-keep class com.google_mlkit_commons.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.**
