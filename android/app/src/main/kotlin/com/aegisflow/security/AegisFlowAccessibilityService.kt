package com.aegisflow.security

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent

/**
 * Privacy-by-Design event-boundary numerical timing stripper + Emergency
 * All-App Freeze Guard.
 *
 * Strictly enforces Content Blindness:
 * - android:canRetrieveWindowContent="false" in XML config.
 * - NEVER reads event.text, event.contentDescription, password flags, or UI trees.
 * - During Emergency Freeze Lock, intercepts non-whitelisted foreground apps
 *   and brings AegisFlow's Emergency Lock screen back to the foreground.
 */
class AegisFlowAccessibilityService : AccessibilityService() {

    private var lastEventTsMs: Long = 0L
    private var lastRedirectTsMs: Long = 0L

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
                // Only anonymous timing delta is emitted — zero character identity.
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
        if (!AppFreezeGuardState.isActiveMode || !AppFreezeGuardState.isFrozen) return
        if (pkg == packageName || pkg == "com.android.systemui") return
        if (AppFreezeGuardState.isPackageAllowed(pkg)) return
        // Debounce rapid relaunches to avoid flicker loops.
        if (nowMs - lastRedirectTsMs < 450L) return
        lastRedirectTsMs = nowMs

        val lockIntent = Intent(this, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
            )
            putExtra(EXTRA_FORCE_LOCK_SCREEN, true)
        }
        startActivity(lockIntent)
    }

    override fun onInterrupt() {
        // Nothing sensitive held in memory.
    }

    companion object {
        const val EXTRA_FORCE_LOCK_SCREEN = "aegisflow_force_lock_screen"
    }
}

/**
 * Thread-safe in-memory Emergency Freeze Guard state updated by Flutter via
 * MethodChannel `syncFreezeGuardState`.
 */
object AppFreezeGuardState {
    @Volatile
    var isFrozen: Boolean = false

    @Volatile
    var isActiveMode: Boolean = true

    @Volatile
    private var allowedPackages: Set<String> = setOf(
        "com.aegisflow.security",
        "com.android.dialer",
        "com.google.android.dialer",
        "com.samsung.android.dialer",
        "com.android.contacts",
        "com.google.android.contacts",
        "com.android.mms",
        "com.google.android.apps.messaging",
        "com.android.settings",
        "com.android.emergency"
    )

    fun update(frozen: Boolean, activeMode: Boolean, allowed: List<String>?) {
        isFrozen = frozen
        isActiveMode = activeMode
        if (allowed != null && allowed.isNotEmpty()) {
            allowedPackages = allowed.toSet() + "com.aegisflow.security"
        }
    }

    fun isPackageAllowed(pkg: String): Boolean = allowedPackages.contains(pkg)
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
