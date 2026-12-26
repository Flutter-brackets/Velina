package com.velinaboutiquesa.app

import androidx.annotation.Keep
import androidx.core.app.NotificationCompat
import com.onesignal.notifications.INotificationReceivedEvent
import com.onesignal.notifications.INotificationServiceExtension

/**
 * Forces every incoming OneSignal push notification onto Velina's code-managed
 * IMPORTANCE_HIGH heads-up channel automatically (app open, backgrounded, or
 * terminated) with zero OneSignal Dashboard category configuration required.
 */
@Keep
class NotificationServiceExtension : INotificationServiceExtension {
    override fun onNotificationReceived(event: INotificationReceivedEvent) {
        NotificationChannelHelper.ensureChannel(event.context)

        event.notification.setExtender { builder ->
            builder
                .setChannelId(NotificationChannelHelper.CHANNEL_ID)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setDefaults(NotificationCompat.DEFAULT_ALL)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
        }
    }
}
