package com.sezapay.pos

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class SezaPayBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED &&
            intent.action != Intent.ACTION_LOCKED_BOOT_COMPLETED
        ) {
            return
        }
        val enabled = context
            .getSharedPreferences(MainActivity.BOOT_PREFS, Context.MODE_PRIVATE)
            .getBoolean(MainActivity.BOOT_ENABLED, false)
        if (!enabled) return
        val launchIntent = context.packageManager
            .getLaunchIntentForPackage(context.packageName)
            ?: return
        launchIntent.addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        )
        context.startActivity(launchIntent)
    }
}
