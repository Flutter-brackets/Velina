package com.velinaboutiquesa.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build

/**
 * Code-driven Android notification channel helper for Velina Boutique.
 *
 * Creates the high-importance channel required for heads-up drop-down banners
 * with sound, vibration, lights, badge, and public lockscreen visibility
 * without requiring manual OneSignal Dashboard category configuration.
 */
object NotificationChannelHelper {
    const val CHANNEL_ID = "velina_high_importance"
    const val CHANNEL_NAME = "Velina Offers & Alerts"
    private const val CHANNEL_DESCRIPTION =
        "High-priority notifications for Velina Boutique offers, new collections, and order updates."

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return

        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return

        val defaultSoundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        val audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val channel = NotificationChannel(
            CHANNEL_ID,
            CHANNEL_NAME,
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = CHANNEL_DESCRIPTION
            enableVibration(true)
            enableLights(true)
            setShowBadge(true)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            setSound(defaultSoundUri, audioAttributes)
        }

        manager.createNotificationChannel(channel)
    }
}
