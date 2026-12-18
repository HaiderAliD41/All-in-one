package com.haider.all_in_one

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object W {
    val names = arrayOf("Fajr", "Sunrise", "Zuhr", "Asr", "Maghrib", "Isha")
    val fard = intArrayOf(0, 2, 3, 4, 5)

    fun dayOf(ms: Long): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(ms))

    fun isRamadan(p: SharedPreferences, day: String): Boolean =
        try { JSONArray(p.getString("ramadan_days", "[]")).let { a -> (0 until a.length()).any { a.getString(it) == day } } } catch (e: Exception) { false }

    /** Label for an upcoming prayer: in Ramadan, Fajr = "Sehri ends" and Maghrib = "Iftar". */
    fun upcoming(p: SharedPreferences, i: Int, ms: Long): String {
        if ((i == 0 || i == 4) && isRamadan(p, dayOf(ms))) return if (i == 0) "Sehri ends" else "Iftar"
        return name(i, ms)
    }

    /** Prayer name at a given time: Zuhr is Jumu'ah on Fridays. */
    fun name(i: Int, millis: Long): String {
        if (i == 2) {
            val c = java.util.Calendar.getInstance()
            c.timeInMillis = millis
            if (c.get(java.util.Calendar.DAY_OF_WEEK) == java.util.Calendar.FRIDAY) return "Jumu'ah"
        }
        return names[i]
    }

    class Day(val date: String, val t: LongArray, val hijri: String)

    fun days(p: SharedPreferences): List<Day> {
        val s = p.getString("prayers", null) ?: return emptyList()
        return try {
            val a = JSONArray(s)
            (0 until a.length()).map { i ->
                val o = a.getJSONObject(i)
                val ta = o.getJSONArray("t")
                Day(o.getString("d"), LongArray(ta.length()) { ta.getLong(it) }, o.optString("h", ""))
            }
        } catch (e: Exception) {
            emptyList()
        }
    }

    fun todayKey(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    fun today(p: SharedPreferences): Day? = days(p).firstOrNull { it.date == todayKey() }

    /** next fard prayer after now: (index into names, time) */
    fun next(p: SharedPreferences, now: Long): Pair<Int, Long>? {
        for (d in days(p)) for (i in fard) if (d.t[i] > now) return Pair(i, d.t[i])
        return null
    }

    /** 0 day, 1 evening, 2 night */
    fun phase(p: SharedPreferences, now: Long): Int {
        val mode = p.getString("themeMode", "auto") ?: "auto"
        if (mode == "day") return 0
        if (mode == "evening") return 1
        if (mode == "night") return 2
        val d = today(p) ?: return 2
        val eve = d.t[4] - 75 * 60_000L
        val night = d.t[5] + 60 * 60_000L
        return when {
            now < d.t[1] -> 2
            now < eve -> 0
            now < night -> 1
            else -> 2
        }
    }

    val bg = intArrayOf(R.drawable.w_bg_day, R.drawable.w_bg_evening, R.drawable.w_bg_night)
    val pill = intArrayOf(R.drawable.w_pill_day, R.drawable.w_pill_evening, R.drawable.w_pill_night)
    val pillDone = intArrayOf(R.drawable.w_pill_done_day, R.drawable.w_pill_done_evening, R.drawable.w_pill_done_night)
    val pillNext = intArrayOf(R.drawable.w_pill_next_day, R.drawable.w_pill_next_evening, R.drawable.w_pill_next_night)
    val btn = intArrayOf(R.drawable.w_btn_day, R.drawable.w_btn_evening, R.drawable.w_btn_night)
    // Same palette as the app (Pal.day / evening / night)
    val text = intArrayOf(Color.parseColor("#1D1D1F"), Color.parseColor("#F4EEFF"), Color.parseColor("#E7EBF0"))
    val muted = intArrayOf(Color.parseColor("#86868B"), Color.parseColor("#C9B8EA"), Color.parseColor("#8792A2"))
    val accent = intArrayOf(Color.parseColor("#0A8C6C"), Color.parseColor("#D7B4FF"), Color.parseColor("#4FD1A5"))
    val good = intArrayOf(Color.parseColor("#0FA37A"), Color.parseColor("#7FE3C0"), Color.parseColor("#4FD1A5"))
    val bad = intArrayOf(Color.parseColor("#D9534F"), Color.parseColor("#FF8A9A"), Color.parseColor("#EF6B6B"))
    val onBtn = intArrayOf(Color.WHITE, Color.parseColor("#1C1233"), Color.BLACK)
    val keys = arrayOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")

    const val ACTION = "com.haider.all_in_one.WIDGET_TAP"

    fun prefs(ctx: Context): SharedPreferences = ctx.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)

    /** Today's marks "p/m/q/-" x5, or blanks if the app hasn't written today yet. */
    fun status(p: SharedPreferences): CharArray {
        val s = if (p.getString("status_date", "") == todayKey()) p.getString("status", "") ?: "" else ""
        return CharArray(5) { s.getOrNull(it) ?: '-' }
    }

    /** Broadcast for a widget tap, handled by WidgetActionReceiver without opening the app. */
    fun tap(ctx: Context, kind: String, arg: String, date: String = todayKey()): PendingIntent {
        val i = Intent(ctx, WidgetActionReceiver::class.java).apply {
            action = ACTION
            putExtra("kind", kind)
            putExtra("arg", arg)
            putExtra("date", date)
            data = Uri.parse("allinone-tap://$kind/$arg/$date") // unique per target
        }
        return PendingIntent.getBroadcast(ctx, ("$kind$arg$date").hashCode(), i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    /** Re-draw every widget of this app. */
    fun refreshAll(ctx: Context) {
        val mgr = AppWidgetManager.getInstance(ctx)
        for (cls in arrayOf(PrayerWidgetProvider::class.java, NextPrayerWidgetProvider::class.java,
                TodayWidgetProvider::class.java, AyahWidgetProvider::class.java, TasbihWidgetProvider::class.java)) {
            val ids = mgr.getAppWidgetIds(ComponentName(ctx, cls))
            if (ids.isEmpty()) continue
            ctx.sendBroadcast(Intent(ctx, cls).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            })
        }
    }

    /** The fard prayer whose time has most recently started: (index into names, its date key, start time). */
    fun current(p: SharedPreferences, now: Long): Triple<Int, String, Long>? {
        var best: Triple<Int, String, Long>? = null
        for (d in days(p)) for (i in fard) if (d.t[i] <= now) {
            if (best == null || d.t[i] > best.third) best = Triple(i, d.date, d.t[i])
        }
        return best
    }

    fun time(ms: Long): String = SimpleDateFormat("h:mm a", Locale.getDefault()).format(Date(ms))
    fun shortTime(ms: Long): String = SimpleDateFormat("h:mm", Locale.getDefault()).format(Date(ms))

    fun open(ctx: Context, host: String): PendingIntent =
        HomeWidgetLaunchIntent.getActivity(ctx, MainActivity::class.java, Uri.parse("allinone://$host"))

    fun countdown(v: RemoteViews, id: Int, target: Long, now: Long) {
        v.setChronometer(id, SystemClock.elapsedRealtime() + (target - now), null, true)
        if (Build.VERSION.SDK_INT >= 24) v.setChronometerCountDown(id, true)
    }

    /** Ask Android to refresh this widget right after [at] (e.g. when a prayer time passes). */
    fun refreshAt(ctx: Context, at: Long, cls: Class<*>) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val ids = AppWidgetManager.getInstance(ctx).getAppWidgetIds(ComponentName(ctx, cls))
        if (ids.isEmpty()) return
        val i = Intent(ctx, cls).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
        }
        val pi = PendingIntent.getBroadcast(ctx, cls.name.hashCode(), i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val whenMs = at + 3000
        try {
            if (Build.VERSION.SDK_INT >= 31 && !am.canScheduleExactAlarms()) {
                am.setAndAllowWhileIdle(AlarmManager.RTC, whenMs, pi)
            } else if (Build.VERSION.SDK_INT >= 23) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC, whenMs, pi)
            } else {
                am.setExact(AlarmManager.RTC, whenMs, pi)
            }
        } catch (e: Exception) {
            am.set(AlarmManager.RTC, whenMs, pi)
        }
    }
}
