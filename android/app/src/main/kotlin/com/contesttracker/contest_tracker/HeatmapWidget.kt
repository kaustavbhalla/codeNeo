package com.contesttracker.contest_tracker

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.widget.RemoteViews
import org.json.JSONObject
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.util.Locale

class HeatmapWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == Intent.ACTION_TIMEZONE_CHANGED ||
            intent.action == Intent.ACTION_DATE_CHANGED) refresh(context)
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        refresh(context)
    }

    companion object {
        const val OPEN = "com.contesttracker.contest_tracker.HEATMAP"
        private const val WEEKS = 18

        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, HeatmapWidget::class.java))
            if (ids.isNotEmpty()) manager.updateAppWidget(ids, views(context))
        }

        fun views(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.heatmap_widget)
            val intent = Intent(context, MainActivity::class.java).setAction(OPEN)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            views.setOnClickPendingIntent(R.id.heatmap_root,
                PendingIntent.getActivity(context, 1, intent, PendingIntent.FLAG_IMMUTABLE))
            val raw = context.getSharedPreferences("widget", Context.MODE_PRIVATE)
                .getString("heatmap", null) ?: return views
            val data = JSONObject(raw)
            val source = data.getString("title")
            if (!data.getBoolean("available")) {
                views.setWidgetHeader(context, source)
                views.setTextViewText(R.id.heatmap_caption, "Open Profile to load activity")
                return views
            }
            val publicTime = data.getBoolean("public")
            val today = LocalDate.now(if (publicTime) ZoneOffset.ofHours(3) else ZoneId.systemDefault())
            val lastSyncDay = LocalDate.parse(data.getString("today"))
            val levels = data.getJSONObject("levels")
            val streak = when {
                today == lastSyncDay -> data.getInt("streak")
                today == lastSyncDay.plusDays(1) && levels.optInt(lastSyncDay.toString()) > 0 -> data.getInt("streak")
                else -> 0
            }
            val zone = when {
                publicTime -> "  ·  UTC+3"
                source == "Codeforces" -> "  ·  Local time"
                else -> ""
            }
            val last = today.minusDays((today.dayOfWeek.value % 7).toLong())
            val first = last.minusWeeks((WEEKS - 1).toLong())
            val format = DateTimeFormatter.ofPattern("d MMM", Locale.ENGLISH)
            val caption = "${first.format(format)} – ${today.format(format)}$zone"
            views.setTextViewText(R.id.heatmap_caption, caption)
            views.setWidgetHeader(context, source, "$streak-day streak")
            views.setImageViewBitmap(R.id.heatmap_grid, drawGrid(data, first, today))
            views.setContentDescription(R.id.heatmap_grid, "Submission activity, $caption")
            return views
        }

        private fun drawGrid(data: JSONObject, first: LocalDate, today: LocalDate): Bitmap {
            val colors = data.getJSONArray("colors")
            val levels = data.getJSONObject("levels")
            val cell = 32f
            val bitmap = Bitmap.createBitmap((cell * WEEKS).toInt(), (cell * 7).toInt(),
                Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            for (i in 0 until WEEKS * 7) {
                val date = first.plusDays(i.toLong())
                if (date > today) break
                val x = (i / 7) * cell
                val y = (i % 7) * cell
                paint.color = colors.getLong(levels.optInt(date.toString(), 0)).toInt()
                canvas.drawRoundRect(x + 2, y + 2, x + cell - 2, y + cell - 2, 5f, 5f, paint)
                if (date == today) {
                    paint.color = android.graphics.Color.WHITE
                    paint.style = Paint.Style.STROKE
                    paint.strokeWidth = 2f
                    canvas.drawRoundRect(x + 2, y + 2, x + cell - 2, y + cell - 2, 5f, 5f, paint)
                }
            }
            return bitmap
        }
    }
}
