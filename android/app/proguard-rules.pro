# StudyMate R8 rules for release builds (T-40).
#
# Flutter's Gradle plugin enables R8 minification and resource shrinking for
# release builds and supplies proguard-android-optimize.txt plus
# flutter_proguard_rules.pro. Only app-level rules live here.

# flutter_local_notifications 23.0.1: the Pause/Stop action receiver and the
# Gson models it deserializes are reached through the manifest and intent
# extras, not by static Java references, and a stripped receiver fails
# silently while the app is dead (T-18). The plugin marks its pieces with
# @Keep; this keeps the whole plugin Java layer intact as belt and braces.
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Gson (used by flutter_local_notifications) reads generic type signatures
# reflectively; keep them so action payloads and pending notifications parse.
-keepattributes Signature
