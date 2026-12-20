package com.contesttracker.contest_tracker

import android.content.Context
import android.graphics.BitmapFactory
import android.view.View
import android.widget.RemoteViews

/** Reuse the bundled platform marks without sending full-size images to the launcher. */
fun RemoteViews.setWidgetHeader(context: Context, source: String, status: String? = null) {
    setTextViewText(R.id.source, source)
    if (status != null) {
        setViewVisibility(R.id.widget_status, View.VISIBLE)
        setTextViewText(R.id.widget_status, status)
    }
    val logo = when (source) {
        "Codeforces" -> "code-forces.png"
        "CodeChef" -> "codecheflogo.png"
        "LeetCode" -> "leetcodelogo.png"
        else -> return
    }
    val options = BitmapFactory.Options().apply { inSampleSize = 8 }
    val bitmap = context.assets.open("flutter_assets/assets/logos/$logo").use {
        BitmapFactory.decodeStream(it, null, options)
    }
    setImageViewBitmap(R.id.widget_logo, bitmap)
    setViewVisibility(R.id.widget_logo, View.VISIBLE)
}
