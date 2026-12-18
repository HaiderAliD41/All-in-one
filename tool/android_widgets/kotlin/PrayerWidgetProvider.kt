package com.haider.all_in_one

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class PrayerWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        val now = System.currentTimeMillis()
        val ph = W.phase(widgetData, now)
        val next = W.next(widgetData, now)
        val today = W.today(widgetData)
        val status = if (widgetData.getString("status_date", "") == W.todayKey()) widgetData.getString("status", "") ?: "" else ""
        val cols = intArrayOf(R.id.p0, R.id.p1, R.id.p2, R.id.p3, R.id.p4)
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.w_prayer)
            v.setInt(R.id.root, "setBackgroundResource", W.bg[ph])
            v.setOnClickPendingIntent(R.id.root, W.open(context, "salah"))
            v.setTextColor(R.id.w_label, W.accent[ph])
            v.setTextColor(R.id.w_hijri, W.muted[ph])
            v.setTextColor(R.id.w_count, W.text[ph])
            v.setTextColor(R.id.w_at, W.muted[ph])
            v.setTextViewText(R.id.w_hijri, today?.hijri ?: "")
            if (next != null) {
                v.setTextViewText(R.id.w_label, "Next · ${W.name(next.first, next.second)}")
                v.setTextViewText(R.id.w_at, "at ${W.time(next.second)}")
                W.countdown(v, R.id.w_count, next.second, now)
                v.setViewVisibility(R.id.w_count, View.VISIBLE)
            } else {
                v.setTextViewText(R.id.w_label, "Open the app to load prayer times")
                v.setViewVisibility(R.id.w_count, View.GONE)
                v.setTextViewText(R.id.w_at, "")
            }
            for ((k, i) in W.fard.withIndex()) {
                val t = today?.t?.getOrNull(i)
                val mark = when (status.getOrNull(k)) { 'p' -> " ✓"; 'q' -> " ↺"; 'm' -> " ✗"; else -> "" }
                v.setTextViewText(cols[k], "${if (t != null) W.name(i, t) else W.names[i]}$mark\n${if (t != null) W.shortTime(t) else "--"}")
                val isNext = next != null && next.first == i && today != null && today.t[i] == next.second
                v.setTextColor(cols[k], if (isNext) W.accent[ph] else if (mark.isNotEmpty()) W.text[ph] else W.muted[ph])
            }
            appWidgetManager.updateAppWidget(id, v)
        }
        if (next != null) W.refreshAt(context, next.second, PrayerWidgetProvider::class.java)
    }
}

class NextPrayerWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        val now = System.currentTimeMillis()
        val ph = W.phase(widgetData, now)
        val next = W.next(widgetData, now)
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.w_next)
            v.setInt(R.id.root, "setBackgroundResource", W.bg[ph])
            v.setOnClickPendingIntent(R.id.root, W.open(context, "salah"))
            v.setTextColor(R.id.w_label, W.accent[ph])
            v.setTextColor(R.id.w_count, W.text[ph])
            if (next != null) {
                v.setTextViewText(R.id.w_label, "${W.name(next.first, next.second)} · ${W.time(next.second)}")
                W.countdown(v, R.id.w_count, next.second, now)
            } else {
                v.setTextViewText(R.id.w_label, "Open the app")
            }
            appWidgetManager.updateAppWidget(id, v)
        }
        if (next != null) W.refreshAt(context, next.second, NextPrayerWidgetProvider::class.java)
    }
}

class TodayWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        val now = System.currentTimeMillis()
        val ph = W.phase(widgetData, now)
        val fresh = widgetData.getString("today_date", "") == W.todayKey()
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.w_today)
            v.setInt(R.id.root, "setBackgroundResource", W.bg[ph])
            v.setOnClickPendingIntent(R.id.root, W.open(context, "tasks"))
            v.setTextColor(R.id.w_title, W.text[ph])
            v.setTextColor(R.id.w_stats, W.accent[ph])
            v.setTextColor(R.id.w_tasks, W.text[ph])
            v.setTextViewText(R.id.w_title, widgetData.getString("today_title", "Today") ?: "Today")
            v.setTextViewText(R.id.w_stats, if (fresh) widgetData.getString("today_stats", "") else "Open the app to refresh")
            v.setTextViewText(R.id.w_tasks, if (fresh) widgetData.getString("today_tasks", "") else (widgetData.getString("today_tasks", "") ?: ""))
            appWidgetManager.updateAppWidget(id, v)
        }
    }
}

class AyahWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        val now = System.currentTimeMillis()
        val ph = W.phase(widgetData, now)
        var text = widgetData.getString("ayah_text", "") ?: ""
        var ref = widgetData.getString("ayah_ref", "") ?: ""
        try {
            val a = org.json.JSONArray(widgetData.getString("ayahs", "[]"))
            for (i in 0 until a.length()) {
                val o = a.getJSONArray(i)
                if (o.getString(0) == W.todayKey()) { text = o.getString(1); ref = o.getString(2) }
            }
        } catch (e: Exception) {}
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.w_ayah)
            v.setInt(R.id.root, "setBackgroundResource", W.bg[ph])
            v.setOnClickPendingIntent(R.id.root, W.open(context, "quran"))
            v.setTextColor(R.id.w_text, W.text[ph])
            v.setTextColor(R.id.w_ref, W.accent[ph])
            v.setTextViewText(R.id.w_text, if (text.isEmpty()) "Open the app to load today's ayah" else "“$text”")
            v.setTextViewText(R.id.w_ref, ref)
            appWidgetManager.updateAppWidget(id, v)
        }
    }
}
