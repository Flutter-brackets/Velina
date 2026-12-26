# Keep OneSignal native notification extension and its default no-arg constructor
# intact under R8 / ProGuard minification.
-keep class com.velinaboutiquesa.app.NotificationServiceExtension {
    public <init>();
    public void onNotificationReceived(com.onesignal.notifications.INotificationReceivedEvent);
}

-keep class * implements com.onesignal.notifications.INotificationServiceExtension {
    public <init>();
    public void onNotificationReceived(com.onesignal.notifications.INotificationReceivedEvent);
}

-keep @androidx.annotation.Keep class * {
    *;
}
