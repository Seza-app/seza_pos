package com.sezapay.pos

import android.app.Service
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.text.InputType
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.inputmethod.InputMethodManager
import android.content.Context
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.Spinner
import android.widget.TextView
import kotlin.math.max

class SezaReceiptOverlayService : Service() {
    private lateinit var windowManager: WindowManager
    private var bubbleView: View? = null
    private var formView: View? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            stopSelf()
            return
        }
        showBubble()
    }

    override fun onDestroy() {
        removeForm()
        removeBubble()
        super.onDestroy()
    }

    private fun overlayType(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    private fun showBubble() {
        if (bubbleView != null) return
        val bubble = TextView(this).apply {
            text = "Seza\nReceipt"
            setTextColor(Color.WHITE)
            textSize = 12f
            gravity = Gravity.CENTER
            setBackgroundColor(Color.rgb(249, 115, 22))
            elevation = dp(8).toFloat()
            setPadding(dp(8), dp(6), dp(8), dp(6))
        }
        val params = WindowManager.LayoutParams(
            dp(78),
            dp(58),
            overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = dp(16)
            y = dp(160)
        }

        var startX = 0
        var startY = 0
        var touchX = 0f
        var touchY = 0f
        var moved = false
        bubble.setOnTouchListener { _, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    startX = params.x
                    startY = params.y
                    touchX = event.rawX
                    touchY = event.rawY
                    moved = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - touchX).toInt()
                    val dy = (event.rawY - touchY).toInt()
                    if (max(kotlin.math.abs(dx), kotlin.math.abs(dy)) > dp(4)) moved = true
                    params.x = startX + dx
                    params.y = startY + dy
                    windowManager.updateViewLayout(bubble, params)
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved) showForm()
                    true
                }
                else -> false
            }
        }

        bubbleView = bubble
        windowManager.addView(bubble, params)
    }

    private fun showForm() {
        removeForm()
        val method = Spinner(this).apply {
            adapter = ArrayAdapter(
                this@SezaReceiptOverlayService,
                android.R.layout.simple_spinner_dropdown_item,
                listOf("MonCash", "Natcash")
            )
        }
        val amount = field("Amount HTG", InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_FLAG_DECIMAL)
        val phone = field("Phone / customer", InputType.TYPE_CLASS_PHONE)
        val reference = field("Reference ID", InputType.TYPE_CLASS_TEXT)
        val fee = field("Fee HTG", InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_FLAG_DECIMAL)
        val total = field("Total charged HTG", InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_FLAG_DECIMAL)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.rgb(248, 250, 252))
            setPadding(dp(14), dp(12), dp(14), dp(12))
            elevation = dp(12).toFloat()
            addView(TextView(this@SezaReceiptOverlayService).apply {
                text = "Transaction Recorded"
                textSize = 18f
                setTextColor(Color.rgb(15, 23, 42))
                gravity = Gravity.CENTER_HORIZONTAL
            })
            addView(method)
            addView(amount)
            addView(phone)
            addView(reference)
            addView(fee)
            addView(total)
            addView(buttonRow(
                button("Save") { submit(method, amount, phone, reference, fee, total, "save") },
                button("Print") { submit(method, amount, phone, reference, fee, total, "print") },
                button("Share") { submit(method, amount, phone, reference, fee, total, "share") },
                button("Close") { removeForm() }
            ))
        }

        val params = WindowManager.LayoutParams(
            dp(330),
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayType(),
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = dp(82)
            softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
        }

        formView = root
        windowManager.addView(root, params)
        amount.requestFocus()
        val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
        imm.showSoftInput(amount, InputMethodManager.SHOW_IMPLICIT)
    }

    private fun field(hint: String, inputTypeValue: Int): EditText {
        return EditText(this).apply {
            this.hint = hint
            inputType = inputTypeValue
            setSingleLine(true)
            textSize = 14f
        }
    }

    private fun button(text: String, onClick: () -> Unit): Button {
        return Button(this).apply {
            this.text = text
            textSize = 11f
            setOnClickListener { onClick() }
        }
    }

    private fun buttonRow(vararg buttons: Button): LinearLayout {
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            buttons.forEach { addView(it, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)) }
        }
    }

    private fun submit(
        method: Spinner,
        amount: EditText,
        phone: EditText,
        reference: EditText,
        fee: EditText,
        total: EditText,
        action: String
    ) {
        val intent = Intent(ACTION_RECEIPT_CONFIRMED).apply {
            setPackage(packageName)
            putExtra("paymentMethod", method.selectedItem?.toString()?.lowercase() ?: "moncash")
            putExtra("amountHTG", amount.text?.toString()?.trim() ?: "")
            putExtra("phone", phone.text?.toString()?.trim() ?: "")
            putExtra("referenceId", reference.text?.toString()?.trim() ?: "")
            putExtra("feeHTG", fee.text?.toString()?.trim() ?: "")
            putExtra("totalHTG", total.text?.toString()?.trim() ?: "")
            putExtra("action", action)
        }
        sendBroadcast(intent)
        removeForm()
    }

    private fun removeBubble() {
        bubbleView?.let {
            try { windowManager.removeView(it) } catch (_: Exception) {}
        }
        bubbleView = null
    }

    private fun removeForm() {
        formView?.let {
            try { windowManager.removeView(it) } catch (_: Exception) {}
        }
        formView = null
    }

    companion object {
        const val ACTION_RECEIPT_CONFIRMED = "com.sezapay.pos.RECEIPT_OVERLAY_CONFIRMED"
    }
}
