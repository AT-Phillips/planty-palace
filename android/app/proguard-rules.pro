# flutter_local_notifications saves reminders with Gson, which reads their types
# at run time. Without these a release build crashes on opening, as soon as a
# reminder has been set. (Flutter picks this file up by its name.)
-keepattributes Signature, *Annotation*
-dontwarn sun.misc.**
-keep class com.dexterous.** { *; }
-keep class * extends com.google.gson.TypeAdapter
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer
-keepclassmembers,allowobfuscation class * {
  @com.google.gson.annotations.SerializedName <fields>;
}
-keep,allowobfuscation,allowshrinking class com.google.gson.reflect.TypeToken
-keep,allowobfuscation,allowshrinking class * extends com.google.gson.reflect.TypeToken
