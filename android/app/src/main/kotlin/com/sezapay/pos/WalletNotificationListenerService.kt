package com.sezapay.pos

import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject

class WalletNotificationListenerService : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val wallet = walletForPackage(sbn.packageName) ?: return
        val extras = sbn.notification.extras
        val title = extras.getCharSequence("android.title")?.toString().orEmpty()
        val text = extras.getCharSequence("android.text")?.toString().orEmpty()
        val bigText = extras.getCharSequence("android.bigText")?.toString().orEmpty()
        val combined = listOf(title, text, bigText)
            .joinToString(" ")
            .replace("\\s+".toRegex(), " ")
            .trim()
        if (combined.isEmpty()) return
        val lower = combined.lowercase()
        val looksLikePayment =
            lower.contains("payment") ||
            lower.contains("received") ||
            lower.contains("transaction") ||
            lower.contains("transfer") ||
            lower.contains("cash") ||
            lower.contains("htg") ||
            lower.contains("gdes")
        if (!looksLikePayment) return

        val payload = JSONObject().apply {
            put("wallet", wallet)
            put("packageName", sbn.packageName)
            put("title", title)
            put("text", text)
            put("bigText", bigText)
            put("postedAt", sbn.postTime.toString())
            put("raw", combined)
        }
        savePendingNotification(payload)
        openSezaForReceipt()

        sendBroadcast(android.content.Intent(ACTION_WALLET_NOTIFICATION).apply {
            setPackage(packageName)
            putExtra("wallet", wallet)
            putExtra("packageName", sbn.packageName)
            putExtra("title", title)
            putExtra("text", text)
            putExtra("bigText", bigText)
            putExtra("postedAt", sbn.postTime.toString())
            putExtra("raw", combined)
        })
    }

    private fun savePendingNotification(payload: JSONObject) {
        val prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        val existing = prefs.getString(PENDING_KEY, "[]") ?: "[]"
        val arr = try {
            JSONArray(existing)
        } catch (_: Exception) {
            JSONArray()
        }
        arr.put(payload)
        while (arr.length() > 12) {
            arr.remove(0)
        }
        prefs.edit().putString(PENDING_KEY, arr.toString()).apply()
    }

    private fun openSezaForReceipt() {
        try {
            val intent = packageManager.getLaunchIntentForPackage(packageName) ?: return
            intent.addFlags(
                android.content.Intent.FLAG_ACTIVITY_NEW_TASK or
                    android.content.Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    android.content.Intent.FLAG_ACTIVITY_CLEAR_TOP
            )
            intent.putExtra("seza_receipt_prompt", "wallet_notification")
            startActivity(intent)
        } catch (_: Exception) {
        }
    }

    private fun walletForPackage(packageName: String): String? {
        return when (packageName) {
            "com.useboom.htwallet",
            "com.digicelgroup.moncash",
            "com.digicel.moncash",
            "com.moncash.haiti" -> "moncash"
            "com.natcash",
            "com.natcom.natcash",
            "ht.natcash" -> "natcash"
            else -> null
        }
    }

    companion object {
        const val ACTION_WALLET_NOTIFICATION =
            "com.sezapay.pos.WALLET_NOTIFICATION_DETECTED"
        const val PREFS_NAME = "seza_wallet_monitor"
        const val PENDING_KEY = "pending_wallet_notifications"
    }
}
