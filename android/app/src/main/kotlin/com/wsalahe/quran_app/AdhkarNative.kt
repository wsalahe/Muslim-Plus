package com.wsalahe.quran_app

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import org.json.JSONArray

/**
 * إشعارات الأذكار كل نصف ساعة بصوت مسجَّل.
 * منبّه نظام (AlarmManager) يعيد جدولة نفسه، فيعمل والتطبيق مغلق وبعد إعادة التشغيل،
 * وقناة إشعار مستقلة لكل مقطع حتى يكون لكل ذكر صوته.
 */
object AdhkarNative {
    const val PREFS = "adhkar"
    const val KEY_ON = "on"
    const val KEY_NEXT = "next_at"
    const val KEY_IDX = "next_idx"
    const val KEY_FIRED = "fired_at"
    const val KEY_LAST = "last_text"
    const val INTERVAL = 30 * 60 * 1000L
    private const val REQ = 4242

    fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** مقاطع الأذكار من assets/adhkar_clips.json: [{"raw":"adhkar_01","text":"أستغفر الله"}] */
    fun clips(c: Context): List<Pair<String, String>> {
        val out = ArrayList<Pair<String, String>>()
        try {
            val arr = JSONArray(c.assets.open("adhkar_clips.json").bufferedReader().use { it.readText() })
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                out.add(Pair(o.optString("raw", ""), o.optString("text", "ذكر")))
            }
        } catch (e: Exception) {
        }
        return out
    }

    private fun rawId(c: Context, name: String): Int =
        if (name.isEmpty()) 0 else c.resources.getIdentifier(name, "raw", c.packageName)

    // إصدار القناة: القنوات لا يمكن تغيير صوتها بعد إنشائها، فرفع الإصدار
    // ينشئ قنوات جديدة بالصوت المسجَّل بدل قنوات النسخة السابقة الصامتة.
    const val CH_VER = 2
    fun channelId(i: Int) = "adhkar_v${CH_VER}_$i"
    fun legacyChannelId(i: Int) = "adhkar_$i"

    /** ينشئ قناة لكل مقطع (صوتها مقطعها) ويحذف القنوات الزائدة عن العدد الحالي. */
    fun ensureChannels(c: Context, count: Int) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val list = clips(c)
        for (i in 0 until count) {
            val name = if (i < list.size) list[i].first else ""
            val id = channelId(i)
            if (nm.getNotificationChannel(id) != null) continue
            val ch = NotificationChannel(id, "أذكار ($i)", NotificationManager.IMPORTANCE_HIGH)
            ch.description = "إشعار ذكر بصوت مسجَّل"
            val rid = rawId(c, name)
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build()
            if (rid != 0) {
                ch.setSound(Uri.parse("android.resource://" + c.packageName + "/raw/" + name), attrs)
            } else {
                ch.setSound(android.provider.Settings.System.DEFAULT_NOTIFICATION_URI, attrs)
            }
            ch.enableVibration(true)
            ch.setShowBadge(false)
            nm.createNotificationChannel(ch)
        }
        for (i in 0 until count) {
            if (nm.getNotificationChannel(legacyChannelId(i)) != null) nm.deleteNotificationChannel(legacyChannelId(i))
        }
        for (i in count until count + 40) {
            if (nm.getNotificationChannel(channelId(i)) != null) nm.deleteNotificationChannel(channelId(i))
        }
    }

    private fun pending(c: Context): PendingIntent {
        val i = Intent(c, AdhkarReceiver::class.java).setAction("com.wsalahe.quran_app.ADHKAR_ALARM")
        var f = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) f = f or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(c, REQ, i, f)
    }

    fun schedule(c: Context, at: Long) {
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = pending(c)
        try {
            if (Build.VERSION.SDK_INT >= 31 && !am.canScheduleExactAlarms()) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            }
        } catch (e: Exception) {
            try {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } catch (e2: Exception) {
            }
        }
        prefs(c).edit().putLong(KEY_NEXT, at).apply()
    }

    fun nextFrom(c: Context, from: Long): Long = from + INTERVAL

    fun cancel(c: Context) {
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.cancel(pending(c))
        prefs(c).edit().putBoolean(KEY_ON, false).putLong(KEY_NEXT, 0L).apply()
    }

    fun enable(c: Context, on: Boolean) {
        val p = prefs(c)
        p.edit().putBoolean(KEY_ON, on).apply()
        if (!on) {
            cancel(c)
            return
        }
        ensureChannels(c, maxOf(clips(c).size, 1))
        schedule(c, nextFrom(c, System.currentTimeMillis()))
    }

    /** يطلق إشعارا الآن ويعيد جدولة التالي. */
    fun fire(c: Context): String {
        val p = prefs(c)
        val list = clips(c)
        val n = maxOf(list.size, 1)
        ensureChannels(c, n)
        var idx = p.getInt(KEY_IDX, 0)
        if (idx >= n) idx = 0
        val clip = if (list.isEmpty()) Pair("", "أستغفر الله") else list[idx]
        val text = clip.second
        val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 24) {
            if (!nm.areNotificationsEnabled()) return "disabled"
        }
        val open = Intent(c, MainActivity::class.java)
            .putExtra("adhkar", true)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        var of = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) of = of or PendingIntent.FLAG_IMMUTABLE
        val openPi = PendingIntent.getActivity(c, 99, open, of)
        val b = NotificationCompat.Builder(c, channelId(idx))
            .setSmallIcon(R.drawable.ic_stat_adhkar)
            .setContentTitle("ذكر")
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setContentIntent(openPi)
            .setAutoCancel(true)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
        try {
            nm.notify(1000 + idx, b.build())
        } catch (e: Exception) {
            return "notify: $e"
        }
        p.edit()
            .putInt(KEY_IDX, (idx + 1) % n)
            .putLong(KEY_FIRED, System.currentTimeMillis())
            .putString(KEY_LAST, text)
            .apply()
        return "ok"
    }
}
