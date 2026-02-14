# Nexa SDK: JNI accesses bean fields by name via GetFieldID.
# R8 must not rename or strip any fields/classes in the SDK.
-keep class com.nexa.sdk.** { *; }
-keepclassmembers class com.nexa.sdk.** { *; }
