# AegisFlow ProGuard / R8 keep rules (ready for when minifyEnabled is turned on)
-keep class com.aegisflow.security.** { *; }
-keep class org.tensorflow.lite.** { *; }
-keep class net.sqlcipher.** { *; }
-keep class androidx.biometric.** { *; }
-dontwarn org.tensorflow.lite.**
-dontwarn net.sqlcipher.**
