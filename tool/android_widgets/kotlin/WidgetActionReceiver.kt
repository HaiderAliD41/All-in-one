package com.haider.all_in_one

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONArray
import org.json.JSONObject

/**
 * Handles taps on widget buttons without opening the app.
 * The change shows on the widget at once and is queued in "pending";
 * the app applies the queue to its data the next time it starts or comes to the front.
 */
class WidgetActionReceiver : BroadcastReceiver() {
    private fun buzz(ctx: Context, ms: Long) {
        try {
            val vib = ctx.getSystemService(Context.VIBRATOR_SERVICE) as android.os.Vibrator
            if (android.os.Build.VERSION.SDK_INT >= 26) {
                vib.vibrate(android.os.VibrationEffect.createOneShot(ms, android.os.VibrationEffect.DEFAULT_AMPLITUDE))
            } else {
                @Suppress("DEPRECATION") vib.vibrate(ms)
            }
        } catch (e: Exception) {}
    }

    override fun onReceive(ctx: Context, intent: Intent) {
        if (intent.action != W.ACTION) return
        val p = W.prefs(ctx)
        val kind = intent.getStringExtra("kind") ?: return
        val arg = intent.getStringExtra("arg") ?: return
        val date = intent.getStringExtra("date") ?: W.todayKey()
        val ed = p.edit()
        val op = JSONObject().put("t", kind).put("d", date).put("at", System.currentTimeMillis())
        when (kind) {
            "prayer" -> {
                // arg = index 0..4 among fard prayers
                val k = arg.toIntOrNull() ?: return
                val newVal: Char
                if (date == W.todayKey()) {
                    val st = W.status(p)
                    newVal = if (st[k] == 'p') '-' else 'p'
                    st[k] = newVal
                    ed.putString("status_date", W.todayKey())
                    ed.putString("status", String(st))
                } else {
                    // yesterday's Isha before Fajr: remember separately
                    val key = "status_$date"
                    val st = (p.getString(key, "-----") ?: "-----").toCharArray()
                    newVal = if (st[k] == 'p') '-' else 'p'
                    st[k] = newVal
                    ed.putString(key, String(st))
                }
                op.put("k", W.keys[W.fard[k]]).put("v", newVal.toString())
            }
            "task" -> {
                val items = try { JSONArray(p.getString("today_items", "[]")) } catch (e: Exception) { JSONArray() }
                var done = false
                for (i in 0 until items.length()) {
                    val o = items.getJSONObject(i)
                    if (o.optString("id") == arg) {
                        done = !o.optBoolean("done")
                        o.put("done", done)
                    }
                }
                ed.putString("today_items", items.toString())
                op.put("id", arg).put("v", done)
            }
            "tasbih" -> {
                if (arg == "inc") {
                    val c = (p.getString("tasbih_w_count", "0") ?: "0").toIntOrNull() ?: 0
                    val pend = (p.getString("tasbih_pending", "0") ?: "0").toIntOrNull() ?: 0
                    val target = (p.getString("tasbih_target", "33") ?: "33").toIntOrNull() ?: 33
                    ed.putString("tasbih_w_count", "${c + 1}")
                    ed.putString("tasbih_pending", "${pend + 1}")
                    buzz(ctx, if (target > 0 && (c + 1) % target == 0) 120L else 18L)
                } else {
                    ed.putString("tasbih_w_count", "0")
                    buzz(ctx, 40L)
                }
                ed.commit()
                W.refreshAll(ctx)
                return
            }
            else -> return
        }
        val pending = try { JSONArray(p.getString("pending", "[]")) } catch (e: Exception) { JSONArray() }
        pending.put(op)
        ed.putString("pending", pending.toString())
        ed.commit()
        W.refreshAll(ctx)
    }
}
