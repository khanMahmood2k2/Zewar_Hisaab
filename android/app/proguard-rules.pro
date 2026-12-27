# Keep Room-generated WorkDatabase implementation used by WorkManager / Google Mobile Ads.
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class * extends androidx.room.RoomDatabase {
    public <init>();
}
-keep class androidx.work.WorkManagerInitializer { *; }
-keep class androidx.startup.** { *; }
-keep class * extends androidx.work.Worker { *; }
-keep class * extends androidx.work.ListenableWorker { *; }

# Keep Google Mobile Ads, Play Services Location & Play Billing reflection targets.
-keep class com.google.android.gms.ads.** { *; }
-keep class com.google.android.gms.location.** { *; }
-keep class com.android.billingclient.** { *; }
