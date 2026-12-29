package com.aegisflow.security

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent

/**
 * Privacy-by-Design event-boundary numerical timing stripper + instant
 * Emergency All-App Freeze Guard.
 *
 * Strictly enforces Content Blindness:
 * - android:canRetrieveWindowContent="false" in XML config.
 * - NEVER reads event.text, event.contentDescription, password flags, or UI trees.
 * - When FROZEN, intercepts every non-whitelisted foreground app immediately
 *   and draws the un-dismissible system overlay (or relaunches AegisFlow).
 */
class AegisFlowAccessibilityService : AccessibilityService() {

    private var lastEventTsMs: Long = 0L
    private var lastRedirectTsMs: Long = 0L

    override fun onServiceConnected() {
        super.onServiceConnected()
        AppFreezeGuardState.ensureLoaded(this)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        event ?: return
        val nowMs = SystemClock.elapsedRealtime()

        if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            handleForegroundPackageGuard(event.packageName?.toString(), nowMs)
            return
        }

        val deltaMs = if (lastEventTsMs > 0L) (nowMs - lastEventTsMs).coerceAtLeast(1L) else 120L
        lastEventTsMs = nowMs

        when (event.eventType) {
            AccessibilityEvent.TYPE_VIEW_CLICKED,
            AccessibilityEvent.TYPE_VIEW_TEXT_SELECTION_CHANGED -> {
                TouchEventBus.emitTiming(
                    mapOf(
                        "type" to "cadence",
                        "timestampMs" to nowMs,
                        "flightMs" to deltaMs.toDouble(),
                        "dwellMs" to (deltaMs * 0.42).coerceIn(25.0, 420.0)
                    )
                )
            }
            AccessibilityEvent.TYPE_VIEW_SCROLLED -> {
                TouchEventBus.emitTiming(
                    mapOf(
                        "type" to "scroll",
                        "timestampMs" to nowMs,
                        "durationMs" to deltaMs.toDouble().coerceIn(30.0, 1500.0)
                    )
                )
            }
            else -> {
                // Ignore all other event types.
            }
        }
    }

    private fun handleForegroundPackageGuard(pkg: String?, nowMs: Long) {
        if (pkg.isNullOrBlank()) return
        AppFreezeGuardState.ensureLoaded(this)

        // Allow our own app or whitelisted Emergency Apps -> hide overlay.
        if (AppFreezeGuardState.isPackageAllowed(pkg) || pkg.startsWith("com.aegisflow.")) {
            AppFreezeOverlayManager.hide()
            return
        }

        if (!AppFreezeGuardState.isActiveMode || !AppFreezeGuardState.isFrozen) {
            AppFreezeOverlayManager.hide()
            return
        }

        // Ignore transient Android System UI popups (status bar / permission dialogs).
        if (pkg == "com.android.systemui") return

        // Show system overlay immediately over the blocked app.
        if (AppFreezeOverlayManager.canDrawOverlay(this)) {
            AppFreezeOverlayManager.show(this, pkg)
        }

        // Also relaunch AegisFlow lock screen cleanly (debounced to avoid flicker).
        if (nowMs - lastRedirectTsMs < 450L) return
        lastRedirectTsMs = nowMs
        AppFreezeOverlayManager.launchAegisLockScreen(this)
    }

    override fun onInterrupt() {
        // Nothing sensitive held in memory.
    }

    companion object {
        const val EXTRA_FORCE_LOCK_SCREEN = "aegisflow_force_lock_screen"
    }
}

/**
 * Thread-safe + locally persisted Emergency Freeze Guard state.
 * Persists strictly in MODE_PRIVATE SharedPreferences (excluded from cloud backup)
 * so background services keep enforcing freeze state even after process restart.
 */
object AppFreezeGuardState {
    private const val PREFS_NAME = "aegisflow_guard_prefs"
    private const val KEY_IS_FROZEN = "is_frozen"
    private const val KEY_IS_ACTIVE_MODE = "is_active_mode"
    private const val KEY_ALLOWED_PACKAGES = "emergency_allowed_packages"

    @Volatile
    private var loaded: Boolean = false

    @Volatile
    var isFrozen: Boolean = false

    @Volatile
    var isActiveMode: Boolean = true

    @Volatile
    private var allowedPackages: Set<String> = setOf("com.aegisflow.security")

    fun ensureLoaded(context: Context) {
        if (loaded) return
        synchronized(this) {
            if (loaded) return
            val prefs = context.applicationContext.getSharedPreferences(
                PREFS_NAME,
                Context.MODE_PRIVATE
            )
            isFrozen = prefs.getBoolean(KEY_IS_FROZEN, false)
            isActiveMode = prefs.getBoolean(KEY_IS_ACTIVE_MODE, true)
            val saved = prefs.getStringSet(KEY_ALLOWED_PACKAGES, null)
            allowedPackages = if (saved != null && saved.isNotEmpty()) {
                saved.toSet() + "com.aegisflow.security"
            } else {
                setOf("com.aegisflow.security")
            }
            loaded = true
        }
    }

    fun update(
        context: Context? = null,
        frozen: Boolean,
        activeMode: Boolean,
        allowed: List<String>?
    ) {
        isFrozen = frozen
        isActiveMode = activeMode
        if (allowed != null) {
            allowedPackages = allowed.toSet() + "com.aegisflow.security"
        }
        if (context != null) {
            val prefs = context.applicationContext.getSharedPreferences(
                PREFS_NAME,
                Context.MODE_PRIVATE
            )
            prefs.edit()
                .putBoolean(KEY_IS_FROZEN, isFrozen)
                .putBoolean(KEY_IS_ACTIVE_MODE, isActiveMode)
                .putStringSet(KEY_ALLOWED_PACKAGES, allowedPackages)
                .apply()
            loaded = true
        }
        if (!isFrozen) {
            AppFreezeOverlayManager.hide()
        }
    }

    fun isPackageAllowed(pkg: String): Boolean {
        return pkg.startsWith("com.aegisflow.") || allowedPackages.contains(pkg)
    }
}

/**
 * Lightweight in-process bus delivering strictly numeric timing maps to Flutter's
 * EventChannel without disk persistence.
 */
object TouchEventBus {
    @Volatile
    private var listener: ((Map<String, Any>) -> Unit)? = null

    fun setListener(cb: ((Map<String, Any>) -> Unit)?) {
        listener = cb
    }

    fun emitTiming(payload: Map<String, Any>) {
        listener?.invoke(payload)
    }
}
