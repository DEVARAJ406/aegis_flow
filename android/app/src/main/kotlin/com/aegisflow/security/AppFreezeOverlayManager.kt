package com.aegisflow.security

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Full-screen, un-dismissible system overlay (`TYPE_APPLICATION_OVERLAY`)
 * blocking EVERY non-whitelisted app while:
 *   isRegistrationComplete == true && protectionEnabled == true && isFrozen == true
 */
object AppFreezeOverlayManager {

    private val mainHandler = Handler(Looper.getMainLooper())
    private var overlayView: View? = null
    private var windowManager: WindowManager? = null
    @Volatile
    private var suppressUntilMs: Long = 0L

    fun canDrawOverlay(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(context)
        } else {
            true
        }
    }

    fun show(context: Context, blockedPackage: String? = null) {
        val appContext = context.applicationContext
        mainHandler.post {
            if (!AppFreezeGuardState.shouldBlockApps()) {
                hideInternal()
                return@post
            }
            if (SystemClock.elapsedRealtime() < suppressUntilMs) {
                return@post
            }
            if (!canDrawOverlay(appContext)) return@post
            if (overlayView != null) return@post

            val wm = appContext.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
                ?: return@post
            windowManager = wm

            val overlayType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE
            }

            @Suppress("DEPRECATION")
            val flags = WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_FULLSCREEN or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON

            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                overlayType,
                flags,
                PixelFormat.OPAQUE
            ).apply {
                gravity = Gravity.CENTER
            }

            val container = object : LinearLayout(appContext) {
                override fun dispatchKeyEvent(event: KeyEvent?): Boolean {
                    if (event?.keyCode == KeyEvent.KEYCODE_BACK ||
                        event?.keyCode == KeyEvent.KEYCODE_ESCAPE
                    ) {
                        return true
                    }
                    return super.dispatchKeyEvent(event)
                }
            }.apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                setPadding(
                    dp(appContext, 28),
                    dp(appContext, 40),
                    dp(appContext, 28),
                    dp(appContext, 40)
                )
                background = GradientDrawable(
                    GradientDrawable.Orientation.TOP_BOTTOM,
                    intArrayOf(
                        Color.parseColor("#450A0A"),
                        Color.parseColor("#7F1D1D"),
                        Color.parseColor("#0F172A")
                    )
                )
                isFocusable = true
                isFocusableInTouchMode = true
                isClickable = true
                requestFocus()
            }

            val badge = TextView(appContext).apply {
                text = "PHONE FROZEN FOR SAFETY"
                setTextColor(Color.parseColor("#FCA5A5"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                setPadding(
                    dp(appContext, 16),
                    dp(appContext, 8),
                    dp(appContext, 16),
                    dp(appContext, 8)
                )
                background = GradientDrawable().apply {
                    setColor(Color.parseColor("#33FFFFFF"))
                    cornerRadius = dp(appContext, 999).toFloat()
                }
            }

            val title = TextView(appContext).apply {
                text = "App Blocked"
                setTextColor(Color.WHITE)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 28f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                setPadding(0, dp(appContext, 24), 0, dp(appContext, 10))
            }

            val subtitle = TextView(appContext).apply {
                text = if (!blockedPackage.isNullOrBlank()) {
                    "This app is locked right now.\nUnlock with your Secret PIN and Fingerprint inside AegisFlow."
                } else {
                    "Your phone is frozen for safety.\nUnlock with your Secret PIN and Fingerprint inside AegisFlow."
                }
                setTextColor(Color.parseColor("#E2E8F0"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
                gravity = Gravity.CENTER
                setLineSpacing(dp(appContext, 4).toFloat(), 1f)
                setPadding(0, 0, 0, dp(appContext, 30))
            }

            val unlockButton = Button(appContext).apply {
                text = "Unlock in AegisFlow"
                setTextColor(Color.parseColor("#0F172A"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
                typeface = Typeface.DEFAULT_BOLD
                isAllCaps = false
                setPadding(
                    dp(appContext, 28),
                    dp(appContext, 14),
                    dp(appContext, 28),
                    dp(appContext, 14)
                )
                background = GradientDrawable().apply {
                    setColor(Color.WHITE)
                    cornerRadius = dp(appContext, 14).toFloat()
                }
                setOnClickListener {
                    suppressUntilMs = SystemClock.elapsedRealtime() + 1500L
                    launchAegisLockScreen(appContext)
                    hideInternal()
                }
            }

            container.addView(badge)
            container.addView(title)
            container.addView(subtitle)
            container.addView(
                unlockButton,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                )
            )

            try {
                wm.addView(container, params)
                overlayView = container
            } catch (_: Throwable) {
                overlayView = null
            }
        }
    }

    fun hide() {
        mainHandler.post { hideInternal() }
    }

    private fun hideInternal() {
        val view = overlayView ?: return
        try {
            windowManager?.removeView(view)
        } catch (_: Throwable) {
            try {
                windowManager?.removeViewImmediate(view)
            } catch (_: Throwable) {
                // Already detached.
            }
        } finally {
            overlayView = null
        }
    }

    fun launchAegisLockScreen(context: Context) {
        val lockIntent = Intent(context, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            putExtra(AegisFlowAccessibilityService.EXTRA_FORCE_LOCK_SCREEN, true)
        }
        try {
            context.startActivity(lockIntent)
        } catch (_: Throwable) {
            // Safe ignore if temporarily suppressed by OS.
        }
    }

    private fun dp(context: Context, value: Int): Int {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            context.resources.displayMetrics
        ).toInt()
    }
}
