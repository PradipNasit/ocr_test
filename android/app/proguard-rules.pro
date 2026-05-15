# ML Kit Text Recognition (google_mlkit_text_recognition): the Android plugin lists
# Chinese / Devanagari / Japanese / Korean recognizers as compileOnly. The app only
# bundles Latin; R8 still sees references from the plugin's initialize() and fails
# with "Missing class" unless we suppress those optional references.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
