package com.wsalahe.quran_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** منبّه الذكر: يطلق الإشعار ثم يعيد جدولة نفسه بعد نصف ساعة. */
class AdhkarReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        try {
            AdhkarNative.fire(ctx)
        } catch (e: Exception) {
            AdhkarNative.prefs(ctx).edit().putString("last_err", "fire: $e").apply()
        }
        if (AdhkarNative.prefs(ctx).getBoolean(AdhkarNative.KEY_ON, false)) {
            AdhkarNative.schedule(ctx, AdhkarNative.nextFrom(ctx, System.currentTimeMillis()))
        }
    }
}

/** إعادة التسليح بعد إعادة تشغيل الهاتف أو تحديث التطبيق أو تغيير الوقت. */
class AdhkarBootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        val p = AdhkarNative.prefs(ctx)
        if (!p.getBoolean(AdhkarNative.KEY_ON, false)) return
        val next = p.getLong(AdhkarNative.KEY_NEXT, 0L)
        val at = if (next > System.currentTimeMillis() + 60_000L) next else AdhkarNative.nextFrom(ctx, System.currentTimeMillis())
        AdhkarNative.ensureChannels(ctx, maxOf(AdhkarNative.clips(ctx).size, 1))
        AdhkarNative.schedule(ctx, at)
    }
}
