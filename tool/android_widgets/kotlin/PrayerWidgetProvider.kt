package com.haider.all_in_one

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray

/** Large prayer widget: countdown + five tappable prayers (tap = mark prayed / undo). */
class PrayerWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        val now = System.currentTimeMillis()
        val ph = W.phase(widgetData, now)
        val next = W.next(widgetData, now)
        val today = W.today(widgetData)
        val status = W.status(widgetData)
        val cur = W.current(widgetData, now)
        val cols = intArrayOf(R.id.p0, R.id.p1, R.id.p2, R.id.p3, R.id.p4)
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.w_prayer)
            v.setInt(R.id.root, "setBackgroundResource", W.bg[ph])
            v.setOnClickPendingIntent(R.id.w_head, W.open(context, "salah"))
            v.setTextColor(R.id.w_label, W.accent[ph])
            v.setTextColor(R.id.w_hijri, W.muted[ph])
            v.setTextColor(R.id.w_count, W.text[ph])
            v.setTextColor(R.id.w_at, W.muted[ph])
            v.setTextColor(R.id.w_hint, W.muted[ph])
            v.setTextViewText(R.id.w_hijri, today?.hijri ?: "")
            if (next != null) {
                v.setTextViewText(R.id.w_label, "Next · ${W.upcoming(widgetData, next.first, next.second)}")
                v.setTextViewText(R.id.w_at, "at ${W.time(next.second)}")
                W.countdown(v, R.id.w_count, next.second, now)
                v.setViewVisibility(R.id.w_count, View.VISIBLE)
            } else {
                v.setTextViewText(R.id.w_label, "Open Sukoon to load prayer times")
                v.setViewVisibility(R.id.w_count, View.GONE)
                v.setTextViewText(R.id.w_at, "")
            }
            for ((k, i) in W.fard.withIndex()) {
                val t = today?.t?.getOrNull(i)
                val st = status[k]
                val mark = when (st) { 'p' -> "✓"; 'q' -> "↺"; 'm' -> "✕"; else -> "○" }
                val name = if (t != null) W.name(i, t) else W.names[i]
                v.setTextViewText(cols[k], "$name\n${if (t != null) W.shortTime(t) else "--"}\n$mark")
                val isCurrent = cur != null && cur.second == W.todayKey() && cur.first == i
                val started = t != null && t <= now
                v.setInt(cols[k], "setBackgroundResource",
                    when {
                        st == 'p' || st == 'q' -> W.pillDone[ph]
                        isCurrent -> W.pillNext[ph]
                        else -> W.pill[ph]
                    })
                v.setTextColor(cols[k], when {
                    st == 'p' || st == 'q' -> W.good[ph]
                    st == 'm' -> W.bad[ph]
                    isCurrent -> W.accent[ph]
                    started -> W.text[ph]
                    else -> W.muted[ph]
                })
                // Prayers that have started can be marked from the widget; future ones open the app.
                v.setOnClickPendingIntent(cols[k], if (started) W.tap(context, "prayer", "$k") else W.open(context, "salah"))
            }
            appWidgetManager.updateAppWidget(id, v)
        }
        if (next != null) W.refreshAt(context, next.second, PrayerWidgetProvider::class.java)
    }
}

/** Small widget: countdown to the next prayer + one button to mark the current prayer. */
class NextPrayerWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        val now = System.currentTimeMillis()
        val ph = W.phase(widgetData, now)
        val next = W.next(widgetData, now)
        val cur = W.current(widgetData, now)
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.w_next)
            v.setInt(R.id.root, "setBackgroundResource", W.bg[ph])
            v.setOnClickPendingIntent(R.id.root, W.open(context, "salah"))
            v.setTextColor(R.id.w_label, W.accent[ph])
            v.setTextColor(R.id.w_count, W.text[ph])
            if (next != null) {
                v.setTextViewText(R.id.w_label, "${W.upcoming(widgetData, next.first, next.second)} · ${W.time(next.second)}")
                W.countdown(v, R.id.w_count, next.second, now)
            } else {
                v.setTextViewText(R.id.w_label, "Open Sukoon")
            }
            if (cur != null) {
                val k = W.fard.indexOf(cur.first)
                val st = if (cur.second == W.todayKey()) W.status(widgetData)[k]
                         else (widgetData.getString("status_${cur.second}", "-----") ?: "-----").getOrElse(k) { '-' }
                val name = W.name(cur.first, cur.third)
                val done = st == 'p' || st == 'q'
                v.setViewVisibility(R.id.w_btn, View.VISIBLE)
                v.setTextViewText(R.id.w_btn, if (done) "✓  $name prayed" else "Mark $name prayed")
                v.setInt(R.id.w_btn, "setBackgroundResource", if (done) W.pillDone[ph] else W.btn[ph])
                v.setTextColor(R.id.w_btn, if (done) W.good[ph] else W.onBtn[ph])
                v.setOnClickPendingIntent(R.id.w_btn, W.tap(context, "prayer", "$k", cur.second))
            } else {
                v.setViewVisibility(R.id.w_btn, View.GONE)
            }
            appWidgetManager.updateAppWidget(id, v)
        }
        if (next != null) W.refreshAt(context, next.second, NextPrayerWidgetProvider::class.java)
    }
}

/** Today widget: summary + up to five tasks you can tick off from the home screen. */
class TodayWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        val now = System.currentTimeMillis()
        val ph = W.phase(widgetData, now)
        val fresh = widgetData.getString("today_date", "") == W.todayKey()
        val items = try { JSONArray(widgetData.getString("today_items", "[]")) } catch (e: Exception) { JSONArray() }
        val rows = intArrayOf(R.id.t0, R.id.t1, R.id.t2, R.id.t3, R.id.t4)
        val status = W.status(widgetData)
        val prayed = status.count { it == 'p' || it == 'q' }
        var doneTasks = 0
        for (i in 0 until items.length()) if (items.getJSONObject(i).optBoolean("done")) doneTasks++
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.w_today)
            v.setInt(R.id.root, "setBackgroundResource", W.bg[ph])
            v.setOnClickPendingIntent(R.id.w_title, W.open(context, "today"))
            v.setOnClickPendingIntent(R.id.w_stats, W.open(context, "today"))
            v.setInt(R.id.w_add, "setBackgroundResource", W.btn[ph])
            v.setTextColor(R.id.w_add, W.onBtn[ph])
            v.setOnClickPendingIntent(R.id.w_add, W.open(context, "tasks"))
            v.setTextColor(R.id.w_title, W.text[ph])
            v.setTextColor(R.id.w_stats, W.accent[ph])
            v.setTextViewText(R.id.w_title, widgetData.getString("today_title", "Today") ?: "Today")
            val extra = widgetData.getString("today_extra", "") ?: ""
            v.setTextViewText(R.id.w_stats,
                if (fresh) "Salah $prayed/5 · Tasks $doneTasks/${items.length()}${if (extra.isNotEmpty()) " · $extra" else ""}"
                else "Open Sukoon to refresh")
            for ((r, rowId) in rows.withIndex()) {
                if (fresh && r < items.length()) {
                    val o = items.getJSONObject(r)
                    val done = o.optBoolean("done")
                    val sub = o.optString("sub")
                    v.setViewVisibility(rowId, View.VISIBLE)
                    v.setTextViewText(rowId, "${if (done) "✓" else "○"}  ${o.optString("title")}${if (sub.isNotEmpty()) "  ·  $sub" else ""}")
                    v.setInt(rowId, "setBackgroundResource", if (done) W.pillDone[ph] else W.pill[ph])
                    v.setTextColor(rowId, if (done) W.muted[ph] else W.text[ph])
                    v.setOnClickPendingIntent(rowId, W.tap(context, "task", o.optString("id")))
                } else if (r == 0) {
                    v.setViewVisibility(rowId, View.VISIBLE)
                    v.setTextViewText(rowId, if (fresh) "No tasks today · tap + to add" else "Open Sukoon to load today's tasks")
                    v.setInt(rowId, "setBackgroundResource", W.pill[ph])
                    v.setTextColor(rowId, W.muted[ph])
                    v.setOnClickPendingIntent(rowId, W.open(context, "tasks"))
                } else {
                    v.setViewVisibility(rowId, View.GONE)
                }
            }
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
            val a = JSONArray(widgetData.getString("ayahs", "[]"))
            for (i in 0 until a.length()) {
                val o = a.getJSONArray(i)
                if (o.getString(0) == W.todayKey()) { text = o.getString(1); ref = o.getString(2) }
            }
        } catch (e: Exception) {}
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.w_ayah)
            v.setInt(R.id.root, "setBackgroundResource", W.bg[ph])
            v.setOnClickPendingIntent(R.id.root, W.open(context, "quran"))
            v.setTextColor(R.id.w_head, W.muted[ph])
            v.setTextColor(R.id.w_text, W.text[ph])
            v.setTextColor(R.id.w_ref, W.accent[ph])
            v.setTextViewText(R.id.w_text, if (text.isEmpty()) "Open Sukoon to load today's ayah" else "“$text”")
            v.setTextViewText(R.id.w_ref, ref)
            appWidgetManager.updateAppWidget(id, v)
        }
    }
}


/** Tasbih: tap the middle to count (with a short vibration), ↺ to reset. */
class TasbihWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        val now = System.currentTimeMillis()
        val ph = W.phase(widgetData, now)
        val count = (widgetData.getString("tasbih_w_count", "0") ?: "0").toIntOrNull() ?: 0
        val target = (widgetData.getString("tasbih_target", "33") ?: "33").toIntOrNull() ?: 33
        val today = (widgetData.getString("tasbih_today", "0") ?: "0").toIntOrNull() ?: 0
        val pending = (widgetData.getString("tasbih_pending", "0") ?: "0").toIntOrNull() ?: 0
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.w_tasbih)
            v.setInt(R.id.root, "setBackgroundResource", W.bg[ph])
            v.setInt(R.id.w_tap, "setBackgroundResource", W.pillNext[ph])
            v.setInt(R.id.w_reset, "setBackgroundResource", W.pill[ph])
            v.setTextColor(R.id.w_phrase, W.accent[ph])
            v.setTextColor(R.id.w_reset, W.text[ph])
            v.setTextColor(R.id.w_ar, W.text[ph])
            v.setTextColor(R.id.w_count, W.text[ph])
            v.setTextColor(R.id.w_sub, W.muted[ph])
            v.setTextViewText(R.id.w_phrase, widgetData.getString("tasbih_phrase", "SubhanAllah") ?: "SubhanAllah")
            v.setTextViewText(R.id.w_ar, widgetData.getString("tasbih_phrase_ar", "") ?: "")
            val shown = if (target > 0) count % target else count
            val rounds = if (target > 0) count / target else 0
            v.setTextViewText(R.id.w_count, if (target > 0 && count > 0 && shown == 0) "$target ✓" else "$shown")
            v.setTextViewText(R.id.w_sub,
                (if (target > 0) "of $target" else "tap to count") +
                (if (rounds > 0) " · $rounds rounds" else "") + " · today ${today + pending}")
            v.setOnClickPendingIntent(R.id.w_tap, W.tap(context, "tasbih", "inc"))
            v.setOnClickPendingIntent(R.id.w_reset, W.tap(context, "tasbih", "reset"))
            v.setOnClickPendingIntent(R.id.w_phrase, W.open(context, "tasbih"))
            appWidgetManager.updateAppWidget(id, v)
        }
    }
}
