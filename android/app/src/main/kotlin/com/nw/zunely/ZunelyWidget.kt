package com.nw.zunely

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.BitmapFactory
import android.view.KeyEvent
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class ZunelyWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.zunely_widget)
            views.setTextViewText(R.id.w_title, widgetData.getString("title", null) ?: "Zunely")
            views.setTextViewText(
                R.id.w_artist,
                widgetData.getString("artist", null) ?: "Open the app to play music"
            )
            val art = widgetData.getString("art", null)
            if (!art.isNullOrEmpty()) {
                val bitmap = BitmapFactory.decodeFile(art)
                if (bitmap != null) views.setImageViewBitmap(R.id.w_art, bitmap)
            }
            val playing = widgetData.getBoolean("playing", false)
            views.setImageViewResource(
                R.id.w_play,
                if (playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play
            )
            views.setOnClickPendingIntent(
                R.id.w_root,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
            )
            views.setOnClickPendingIntent(R.id.w_prev, mediaIntent(context, KeyEvent.KEYCODE_MEDIA_PREVIOUS, 1))
            views.setOnClickPendingIntent(R.id.w_play, mediaIntent(context, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE, 2))
            views.setOnClickPendingIntent(R.id.w_next, mediaIntent(context, KeyEvent.KEYCODE_MEDIA_NEXT, 3))
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    private fun mediaIntent(context: Context, key: Int, code: Int): PendingIntent {
        val intent = Intent(Intent.ACTION_MEDIA_BUTTON)
        intent.component = ComponentName(context, "com.ryanheise.audioservice.MediaButtonReceiver")
        intent.putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, key))
        return PendingIntent.getBroadcast(
            context,
            code,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}
