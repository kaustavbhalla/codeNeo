package com.contesttracker.contest_tracker

import android.content.ActivityNotFoundException
import android.app.Dialog
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.widget.TextView
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.widget.FrameLayout
import android.provider.CalendarContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private lateinit var heatmapChannel: MethodChannel

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == HeatmapWidget.OPEN && ::heatmapChannel.isInitialized) {
            heatmapChannel.invokeMethod("open", null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        heatmapChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "codeneo/heatmap")
        heatmapChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    val data = JSONObject(call.arguments as Map<*, *>)
                    getSharedPreferences("widget", MODE_PRIVATE).edit()
                        .putString("heatmap", data.toString()).apply()
                    HeatmapWidget.refresh(this)
                    result.success(null)
                }
                "preview" -> {
                    showWidgetPreview(heatmap = true)
                    result.success(null)
                }
                "opened" -> {
                    val open = intent.action == HeatmapWidget.OPEN
                    if (open) intent.action = Intent.ACTION_MAIN
                    result.success(open)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "codeneo/contests")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "contests" -> {
                        val items = JSONArray(call.arguments as List<*>)
                        getSharedPreferences("widget", MODE_PRIVATE).edit()
                            .putString("contests", items.toString()).apply()
                        ContestWidget.refresh(this)
                        result.success(null)
                    }
                    "previewWidget" -> {
                        showWidgetPreview()
                        result.success(null)
                    }
                    "calendar" -> {
                        val intent = Intent(Intent.ACTION_INSERT, CalendarContract.Events.CONTENT_URI)
                            .putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, call.argument<Long>("start")!!)
                            .putExtra(CalendarContract.EXTRA_EVENT_END_TIME, call.argument<Long>("end")!!)
                            .putExtra(CalendarContract.Events.TITLE, call.argument<String>("title"))
                            .putExtra(CalendarContract.Events.DESCRIPTION, call.argument<String>("description"))
                        try {
                            startActivity(intent)
                            result.success(true)
                        } catch (e: ActivityNotFoundException) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun showWidgetPreview(heatmap: Boolean = false) {
        val manager = AppWidgetManager.getInstance(this)
        val provider = if (heatmap) HeatmapWidget::class.java else ContestWidget::class.java
        val views = if (heatmap) HeatmapWidget.views(this) else ContestWidget.views(this)
        val dialog = Dialog(this, android.R.style.Theme_Material_Dialog_NoActionBar)
        dialog.requestWindowFeature(Window.FEATURE_NO_TITLE)
        dialog.setContentView(R.layout.widget_preview)
        dialog.setCanceledOnTouchOutside(true)
        val frame = dialog.findViewById<FrameLayout>(R.id.widget_preview)
        val preview = views.apply(this, frame)
        preview.setOnClickListener(null)
        preview.isClickable = false
        frame.addView(preview)

        val font = Typeface.createFromAsset(assets, "flutter_assets/assets/fonts/SpaceGrotesk-SemiBold.otf")
        dialog.findViewById<TextView>(R.id.widget_title).apply {
            text = if (heatmap) "Activity heatmap" else "Next contest"
            typeface = font
        }
        dialog.findViewById<View>(R.id.widget_close).setOnClickListener { dialog.dismiss() }
        val pin = dialog.findViewById<TextView>(R.id.widget_pin)
        if (Build.VERSION.SDK_INT >= 26 && manager.isRequestPinAppWidgetSupported) {
            pin.typeface = font
            pin.setOnClickListener {
                dialog.dismiss()
                manager.requestPinAppWidget(ComponentName(this, provider), null, null)
            }
        } else {
            pin.visibility = View.GONE
            dialog.findViewById<View>(R.id.widget_help).visibility = View.VISIBLE
        }
        val density = resources.displayMetrics.density
        val width = (minOf(resources.configuration.screenWidthDp - 24, 440) * density).toInt()
        dialog.window?.apply {
            setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            setGravity(Gravity.BOTTOM)
            attributes = attributes.apply { y = (12 * density).toInt() }
            setDimAmount(0.68f)
            setLayout(width, ViewGroup.LayoutParams.WRAP_CONTENT)
        }
        dialog.show()
    }
}
