# Release shrinking. Native code is loaded by name from Dart FFI, so these
# rules only protect the Java/Kotlin plugins R8 would otherwise rename.

-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.embedding.**

# flutter_rust_bridge talks to librust_lib_keyvault.so through dart:ffi.
# There is no Java bridge class to keep.

-keep class io.flutter.plugins.localauth.** { *; }
-keep class io.flutter.plugins.sharedpreferences.** { *; }
-keep class io.flutter.plugins.pathprovider.** { *; }
-keep class com.mr.flutter.plugin.filepicker.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }

-keep class app.keyvault.keyvault.KeyvaultAutofillService { *; }
-keep class app.keyvault.keyvault.AutofillActivity { *; }
-keep class androidx.autofill.** { *; }

-keep class app.keyvault.keyvault.KeyvaultCredentialProviderService { *; }
-keep class app.keyvault.keyvault.PasskeyProviderActivity { *; }
-keep class androidx.credentials.** { *; }
-dontwarn androidx.credentials.**

-keep class androidx.biometric.** { *; }
-keep class androidx.security.crypto.** { *; }
-dontwarn androidx.biometric.**
-dontwarn androidx.security.crypto.**

-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keepclassmembers class * {
    @androidx.annotation.Keep *;
}

# mobile_scanner / CameraX / ML Kit barcode scanning. Release builds minify
# with R8, which otherwise strips the classes the camera pipeline loads by name.
-keep class dev.steenbakker.mobile_scanner.** { *; }
-keep class androidx.camera.** { *; }
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_barcode.** { *; }
-keep class com.google.android.libraries.barhopper.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.internal.mlkit_vision_barcode.**
-dontwarn com.google.android.libraries.barhopper.**
