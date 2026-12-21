# ML Kit face detection breaks under R8: its internal classes are reached by reflection and
# every frame failed with "NullPointerException ... getClass()" in release builds.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_** { *; }
-keep class com.google.android.gms.vision.** { *; }
-dontwarn com.google.mlkit.**
# TensorFlow Lite (face model) loads its Java side by reflection too
-keep class org.tensorflow.lite.** { *; }
-dontwarn org.tensorflow.lite.**
