package com.sezapay.pos

import android.Manifest
import android.app.admin.DevicePolicyManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.text.TextUtils
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray

class MainActivity : FlutterActivity() {
    private val methodChannelName = "com.sezapay.pos/receipt_overlay"
    private val walletMethodChannelName = "com.sezapay.pos/external_wallet_apps"
    private val platformMethodChannelName = "com.sezapay.pos/platform"
    private val eventChannelName = "com.sezapay.pos/receipt_overlay_events"
    private val walletEventChannelName = "com.sezapay.pos/wallet_monitor_events"
    private var eventSink: EventChannel.EventSink? = null
    private var walletEventSink: EventChannel.EventSink? = null

    private val overlayReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != SezaReceiptOverlayService.ACTION_RECEIPT_CONFIRMED) return
            val payload = hashMapOf<String, Any?>(
                "paymentMethod" to intent.getStringExtra("paymentMethod"),
                "amountHTG" to intent.getStringExtra("amountHTG"),
                "phone" to intent.getStringExtra("phone"),
                "referenceId" to intent.getStringExtra("referenceId"),
                "feeHTG" to intent.getStringExtra("feeHTG"),
                "totalHTG" to intent.getStringExtra("totalHTG"),
                "action" to intent.getStringExtra("action")
            )
            eventSink?.success(payload)
        }
    }

    private val walletNotificationReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != WalletNotificationListenerService.ACTION_WALLET_NOTIFICATION) return
            val payload = hashMapOf<String, Any?>(
                "wallet" to intent.getStringExtra("wallet"),
                "packageName" to intent.getStringExtra("packageName"),
                "title" to intent.getStringExtra("title"),
                "text" to intent.getStringExtra("text"),
                "bigText" to intent.getStringExtra("bigText"),
                "postedAt" to intent.getStringExtra("postedAt"),
                "raw" to intent.getStringExtra("raw")
            )
            walletEventSink?.success(payload)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasOverlayPermission" -> result.success(hasOverlayPermission())
                    "requestOverlayPermission" -> {
                        requestOverlayPermission()
                        result.success(null)
                    }
                    "startOverlay" -> {
                        if (!hasOverlayPermission()) {
                            result.error("overlay_permission_required", "Display over other apps permission is required.", null)
                            return@setMethodCallHandler
                        }
                        val serviceIntent = Intent(this, SezaReceiptOverlayService::class.java)
                        startService(serviceIntent)
                        result.success(true)
                    }
                    "stopOverlay" -> {
                        stopService(Intent(this, SezaReceiptOverlayService::class.java))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, walletMethodChannelName)
            .setMethodCallHandler { call, result ->
                val wallet = call.argument<String>("wallet") ?: ""
                when (call.method) {
                    "hasNotificationListenerPermission" -> result.success(hasNotificationListenerPermission())
                    "requestNotificationListenerPermission" -> {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(null)
                    }
                    "getPendingWalletNotifications" -> result.success(getPendingWalletNotifications())
                    "clearPendingWalletNotifications" -> {
                        clearPendingWalletNotifications()
                        result.success(null)
                    }
                    "isWalletInstalled" -> result.success(findWalletLaunchIntent(wallet) != null)
                    "launchWallet" -> {
                        val intent = findWalletLaunchIntent(wallet)
                        if (intent == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, platformMethodChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "inspectReadiness" -> result.success(inspectReadiness())
                    "openWifiSettings" -> {
                        startActivity(Intent(Settings.ACTION_WIFI_SETTINGS))
                        result.success(null)
                    }
                    "openAppUpdate" -> {
                        openExternalUri(
                            Uri.parse("market://details?id=$packageName"),
                            Uri.parse("https://play.google.com/store/apps/details?id=$packageName")
                        )
                        result.success(null)
                    }
                    "contactSupport" -> {
                        openExternalUri(
                            Uri.parse("https://wa.me/19549018690?text=SezaPay%20support"),
                            Uri.parse("https://sezapay.com")
                        )
                        result.success(null)
                    }
                    "getLaunchOnBoot" -> {
                        result.success(
                            getSharedPreferences(BOOT_PREFS, MODE_PRIVATE)
                                .getBoolean(BOOT_ENABLED, false)
                        )
                    }
                    "setLaunchOnBoot" -> {
                        val enabled = call.argument<Boolean>("enabled") == true
                        getSharedPreferences(BOOT_PREFS, MODE_PRIVATE)
                            .edit()
                            .putBoolean(BOOT_ENABLED, enabled)
                            .apply()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, walletEventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    walletEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    walletEventSink = null
                }
            })
    }

    override fun onStart() {
        super.onStart()
        val filter = IntentFilter(SezaReceiptOverlayService.ACTION_RECEIPT_CONFIRMED)
        val walletFilter = IntentFilter(WalletNotificationListenerService.ACTION_WALLET_NOTIFICATION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(overlayReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            registerReceiver(walletNotificationReceiver, walletFilter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(overlayReceiver, filter)
            @Suppress("DEPRECATION")
            registerReceiver(walletNotificationReceiver, walletFilter)
        }
    }

    override fun onStop() {
        try {
            unregisterReceiver(overlayReceiver)
        } catch (_: Exception) {
        }
        try {
            unregisterReceiver(walletNotificationReceiver)
        } catch (_: Exception) {
        }
        super.onStop()
    }

    private fun hasNotificationListenerPermission(): Boolean {
        val enabled = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
        if (enabled.isNullOrBlank()) return false
        val expected = "$packageName/${WalletNotificationListenerService::class.java.name}"
        val splitter = TextUtils.SimpleStringSplitter(':')
        splitter.setString(enabled)
        while (splitter.hasNext()) {
            val item = splitter.next()
            if (item.equals(expected, ignoreCase = true) || item.startsWith("$packageName/", ignoreCase = true)) {
                return true
            }
        }
        return false
    }

    private fun getPendingWalletNotifications(): List<Map<String, String>> {
        val prefs = getSharedPreferences(WalletNotificationListenerService.PREFS_NAME, MODE_PRIVATE)
        val raw = prefs.getString(WalletNotificationListenerService.PENDING_KEY, "[]") ?: "[]"
        val out = mutableListOf<Map<String, String>>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                out.add(mapOf(
                    "wallet" to obj.optString("wallet"),
                    "packageName" to obj.optString("packageName"),
                    "title" to obj.optString("title"),
                    "text" to obj.optString("text"),
                    "bigText" to obj.optString("bigText"),
                    "postedAt" to obj.optString("postedAt"),
                    "raw" to obj.optString("raw")
                ))
            }
        } catch (_: Exception) {
        }
        return out
    }

    private fun clearPendingWalletNotifications() {
        getSharedPreferences(WalletNotificationListenerService.PREFS_NAME, MODE_PRIVATE)
            .edit()
            .putString(WalletNotificationListenerService.PENDING_KEY, "[]")
            .apply()
    }

    private fun hasOverlayPermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)
    }

    private fun requestOverlayPermission() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)) return
        val uri = Uri.parse("package:$packageName")
        val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, uri)
        startActivity(intent)
    }

    private fun inspectReadiness(): Map<String, Any> {
        val packageInfo = packageManager.getPackageInfo(packageName, 0)
        val installedVersion = packageInfo.versionName ?: "0.0.0"
        val hasTouchscreen = packageManager.hasSystemFeature(
            PackageManager.FEATURE_TOUCHSCREEN
        )
        val internetGranted = checkSelfPermission(Manifest.permission.INTERNET) ==
            PackageManager.PERMISSION_GRANTED
        val devicePolicy = getSystemService(Context.DEVICE_POLICY_SERVICE) as
            DevicePolicyManager
        val managed = devicePolicy.isDeviceOwnerApp(packageName) ||
            devicePolicy.isProfileOwnerApp(packageName)
        return mapOf(
            "hardwareAvailable" to hasTouchscreen,
            "permissionsGranted" to internetGranted,
            "managedDeviceAuthorized" to managed,
            "manufacturer" to Build.MANUFACTURER,
            "model" to Build.MODEL,
            "installedVersion" to installedVersion
        )
    }

    private fun openExternalUri(primary: Uri, fallback: Uri) {
        try {
            startActivity(Intent(Intent.ACTION_VIEW, primary))
        } catch (_: Exception) {
            startActivity(Intent(Intent.ACTION_VIEW, fallback))
        }
    }

    private fun findWalletLaunchIntent(wallet: String): Intent? {
        val normalized = wallet.trim().lowercase()
        val candidates = when (normalized) {
            "moncash" -> listOf(
                "com.useboom.htwallet",
                "com.digicelgroup.moncash",
                "com.digicel.moncash",
                "com.moncash.haiti"
            )
            "natcash" -> listOf(
                "com.natcash",
                "com.natcom.natcash",
                "ht.natcash"
            )
            else -> emptyList()
        }

        for (pkg in candidates) {
            val launchIntent = packageManager.getLaunchIntentForPackage(pkg)
            if (launchIntent != null) return launchIntent
        }
        return null
    }

    companion object {
        const val BOOT_PREFS = "sezaos_boot_preferences"
        const val BOOT_ENABLED = "launch_on_boot"
    }
}
