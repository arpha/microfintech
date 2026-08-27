# Flutter
-keep class io.flutter.** { *; }
-keep class com.paguyuban.microfintech.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.embedding.**

# Firebase
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# Firestore
-keep class com.google.cloud.firestore.** { *; }
-keep class io.grpc.** { *; }
-dontwarn io.grpc.**

# Firebase Auth
-keep class com.google.firebase.auth.** { *; }

# Firebase Messaging
-keep class com.google.firebase.messaging.** { *; }

# Firebase Storage
-keep class com.google.firebase.storage.** { *; }

# Cloud Functions
-keep class com.google.firebase.functions.** { *; }

# Google Mobile Ads (AdMob)
-keep class com.google.android.gms.ads.** { *; }
-dontwarn com.google.android.gms.ads.**

# In-App Purchase / Billing
-keep class com.android.vending.billing.** { *; }
-keep class com.android.billingclient.** { *; }

# Geolocator
-keep class com.baseflow.geolocator.** { *; }

# Camera / CameraX
-keep class androidx.camera.** { *; }
-dontwarn androidx.camera.**

# Image Picker
-keep class io.flutter.plugins.imagepicker.** { *; }

# Image Cropper  
-keep class com.yalantis.ucrop.** { *; }
-dontwarn com.yalantis.ucrop.**

# Mobile Scanner (ML Kit / Barcode)
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**

# URL Launcher
-keep class io.flutter.plugins.urllauncher.** { *; }

# Share Plus
-keep class dev.fluttercommunity.plus.** { *; }

# Package Info Plus
-keep class dev.fluttercommunity.plus.packageinfo.** { *; }

# Flutter Local Notifications
-keep class com.dexterous.** { *; }
-dontwarn com.dexterous.**

# Audioplayers
-keep class xyz.luan.audioplayers.** { *; }

# Open Filex
-keep class com.crazecoder.openfile.** { *; }

# WebView
-keep class io.flutter.plugins.webviewflutter.** { *; }

# Printing
-keep class net.nfet.flutter.printing.** { *; }

# Android Intent Plus  
-keep class dev.fluttercommunity.plus.androidintent.** { *; }

# Shared Preferences
-keep class io.flutter.plugins.sharedpreferences.** { *; }

# Path Provider
-keep class io.flutter.plugins.pathprovider.** { *; }

# File Picker
-keep class com.mr.flutter.plugin.filepicker.** { *; }

# SQLite
-keep class com.tekartik.sqflite.** { *; }

# Flutter Image Compress
-keep class com.pnikosis.materialishprogress.** { *; }
-keep class com.example.flutterimagecompress.** { *; }

# AndroidX
-keep class androidx.** { *; }
-dontwarn androidx.**

# Kotlin
-keep class kotlin.** { *; }
-dontwarn kotlin.**
-keep class kotlinx.** { *; }
-dontwarn kotlinx.**

# Keep annotations
-keepattributes *Annotation*
-keepattributes SourceFile,LineNumberTable
-keepattributes Signature
-keepattributes Exceptions
-keepattributes InnerClasses
-keepattributes EnclosingMethod

# Prevent R8 from removing model classes used by Firestore serialization
-keepclassmembers class * {
    @com.google.firebase.firestore.PropertyName *;
}

# General: keep classes with native methods
-keepclasseswithmembernames class * {
    native <methods>;
}

# Keep Parcelable
-keepclassmembers class * implements android.os.Parcelable {
    public static final ** CREATOR;
}

# Keep Serializable
-keepclassmembers class * implements java.io.Serializable {
    static final long serialVersionUID;
    private static final java.io.ObjectStreamField[] serialPersistentFields;
    !static !transient <fields>;
    private void writeObject(java.io.ObjectOutputStream);
    private void readObject(java.io.ObjectInputStream);
    java.lang.Object writeReplace();
    java.lang.Object readResolve();
}

# Keep R classes
-keepclassmembers class **.R$* {
    public static <fields>;
}
