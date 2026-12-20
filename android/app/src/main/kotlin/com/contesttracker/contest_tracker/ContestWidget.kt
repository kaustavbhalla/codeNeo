package com.contesttracker.contest_tracker

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONArray
import android.text.format.DateFormat
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.Date

class ContestWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == Intent.ACTION_TIMEZONE_CHANGED) refresh(context)
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        refresh(context)
    }

    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, ContestWidget::class.java))
            if (ids.isNotEmpty()) manager.updateAppWidget(ids, views(context))
        }

        fun views(context: Context): RemoteViews {
            val raw = context.getSharedPreferences("widget", Context.MODE_PRIVATE)
                .getString("contests", "[]")
            val items = JSONArray(raw)
            val now = System.currentTimeMillis()
            val next = (0 until items.length()).asSequence().map { items.getJSONObject(it) }
                .filter { it.getLong("end") > now }
                .minByOrNull { if (it.getLong("start") > now) it.getLong("start") else Long.MAX_VALUE }
            val views = RemoteViews(context.packageName, R.layout.contest_widget)
            if (next != null) {
                val live = next.getLong("start") <= now
                val time = next.getLong(if (live) "end" else "start")
                val label = if (live) "Ends " else "Starts "
                val date = Date(time)
                val day = SimpleDateFormat("d MMM", Locale.getDefault()).format(date)
                val clock = DateFormat.getTimeFormat(context).format(date)
                views.setWidgetHeader(context, next.getString("platform"), if (live) "LIVE" else "UP NEXT")
                views.setTextViewText(R.id.contest, next.getString("name"))
                views.setTextViewText(R.id.start, "$label$day  ·  $clock")
            } else {
                views.setTextViewText(R.id.contest, "No upcoming contests saved")
            }
            val intent = Intent(context, MainActivity::class.java)
            val action = PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_IMMUTABLE)
            views.setOnClickPendingIntent(R.id.widget_root, action)
            return views
        }
    }
}
