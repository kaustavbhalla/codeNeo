# The notification plugin reads pending alarms via Gson using anonymous TypeTokens.
-keepattributes Signature,*Annotation*,InnerClasses,EnclosingMethod
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken { *; }
# Stored alarms must remain readable after an app update.
-keep class com.dexterous.flutterlocalnotifications.models.** { *; }
