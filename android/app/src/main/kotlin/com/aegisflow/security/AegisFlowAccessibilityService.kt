package com.aegisflow.security

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent

/**
 * Privacy-by-Design event-boundary numerical timing stripper + instant
 * Emergency All-App Freeze Guard.
 *
 * Strictly enforces Content Blindness (`canRetrieveWindowContent="false"`).
 * Only blocks apps when ALL THREE are true:
 *   isRegistrationComplete == true && protectionEnabled == true && isFrozen == true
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
            else -> Unit
        }
    }

    private fun handleForegroundPackageGuard(pkg: String?, nowMs: Long) {
        if (pkg.isNullOrBlank()) return
        AppFreezeGuardState.ensureLoaded(this)

        // Never block during registration/setup or when unfrozen.
        if (!AppFreezeGuardState.shouldBlockApps()) {
            AppFreezeOverlayManager.hide()
            return
        }

        // Always allow AegisFlow itself, whitelisted Emergency Apps, Home Launcher & System UI.
        if (AppFreezeGuardState.isAlwaysAllowed(this, pkg)) {
            AppFreezeOverlayManager.hide()
            return
        }

        // Blocked user app detected while frozen -> cover screen immediately.
        if (AppFreezeOverlayManager.canDrawOverlay(this)) {
            AppFreezeOverlayManager.show(this, pkg)
        }

        if (nowMs - lastRedirectTsMs < 450L) return
        lastRedirectTsMs = nowMs
        AppFreezeOverlayManager.launchAegisLockScreen(this)
    }

    override fun onInterrupt() = Unit

    companion object {
        const val EXTRA_FORCE_LOCK_SCREEN = "aegisflow_force_lock_screen"
    }
}

/**
 * Single source of truth in device-local MODE_PRIVATE SharedPreferences
 * (excluded from Google Drive backup / device transfer).
 * Uses synchronous `commit()` so background services see updates immediately.
 */
object AppFreezeGuardState {
    private const val PREFS_NAME = "aegisflow_guard_prefs"
    private const val KEY_REG_COMPLETE = "is_registration_complete"
    private const val KEY_PROTECTION_ENABLED = "protection_enabled"
    private const val KEY_IS_FROZEN = "is_frozen"
    private const val KEY_ALLOWED_PACKAGES = "emergency_allowed_packages"

    @Volatile
    private var loaded: Boolean = false

    @Volatile
    var isRegistrationComplete: Boolean = false

    @Volatile
    var protectionEnabled: Boolean = false

    @Volatile
    var isFrozen: Boolean = false

    @Volatile
    private var allowedPackages: Set<String> = emptySet()

    @Volatile
    private var cachedLauncherPkg: String? = null

    fun ensureLoaded(context: Context) {
        if (loaded) return
        synchronized(this) {
            if (loaded) return
            val prefs = context.applicationContext.getSharedPreferences(
                PREFS_NAME,
                Context.MODE_PRIVATE
            )
            isRegistrationComplete = prefs.getBoolean(KEY_REG_COMPLETE, false)
            protectionEnabled = prefs.getBoolean(KEY_PROTECTION_ENABLED, false)
            isFrozen = prefs.getBoolean(KEY_IS_FROZEN, false)
            val saved = prefs.getStringSet(KEY_ALLOWED_PACKAGES, null)
            allowedPackages = saved?.toSet() ?: emptySet()
            loaded = true
        }
    }

    /** True ONLY when setup is complete, protection is ON, AND phone is frozen. */
    fun shouldBlockApps(): Boolean {
        return isRegistrationComplete && protectionEnabled && isFrozen
    }

    fun update(
        context: Context,
        registrationComplete: Boolean,
        frozen: Boolean,
        activeMode: Boolean,
        allowed: List<String>?
    ) {
        isRegistrationComplete = registrationComplete
        protectionEnabled = activeMode
        // Never allow frozen=true while registration is incomplete.
        isFrozen = if (registrationComplete) frozen else false
        if (allowed != null) {
            allowedPackages = allowed.toSet()
        }

        val prefs = context.applicationContext.getSharedPreferences(
            PREFS_NAME,
            Context.MODE_PRIVATE
        )
        prefs.edit()
            .putBoolean(KEY_REG_COMPLETE, isRegistrationComplete)
            .putBoolean(KEY_PROTECTION_ENABLED, protectionEnabled)
            .putBoolean(KEY_IS_FROZEN, isFrozen)
            .putStringSet(KEY_ALLOWED_PACKAGES, allowedPackages)
            .commit()
        loaded = true

        if (!shouldBlockApps()) {
            AppFreezeOverlayManager.hide()
        }
    }

    fun isAlwaysAllowed(context: Context, pkg: String): Boolean {
        if (pkg == context.packageName || pkg.startsWith("com.aegisflow.")) return true
        if (pkg == "com.android.systemui") return true
        if (allowedPackages.contains(pkg)) return true
        val launcher = getDefaultHomeLauncher(context)
        if (launcher != null && pkg == launcher) return true
        return false
    }

    private fun getDefaultHomeLauncher(context: Context): String? {
        cachedLauncherPkg?.let { return it }
        return try {
            val intent = Intent(Intent.ACTION_MAIN).apply {
                addCategory(Intent.CATEGORY_HOME)
            }
            val resolveInfo = context.packageManager.resolveActivity(
                intent,
                PackageManager.MATCH_DEFAULT_ONLY
            )
            val pkg = resolveInfo?.activityInfo?.packageName
            if (!pkg.isNullOrBlank()) {
                cachedLauncherPkg = pkg
            }
            pkg
        } catch (_: Throwable) {
            null
        }
    }
}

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
