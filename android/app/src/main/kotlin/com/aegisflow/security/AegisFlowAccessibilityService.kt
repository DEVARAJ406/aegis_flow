package com.aegisflow.security

import android.accessibilityservice.AccessibilityService
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent

/**
 * Privacy-by-Design event-boundary numerical timing stripper.
 *
 * Strictly enforces Content Blindness:
 * - android:canRetrieveWindowContent="false" in XML config.
 * - NEVER reads event.text, event.contentDescription, password flags, or UI trees.
 * - Discards everything except monotonic millisecond timestamps and event cadence.
 */
class AegisFlowAccessibilityService : AccessibilityService() {

    private var lastEventTsMs: Long = 0L

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        event ?: return
        val nowMs = SystemClock.elapsedRealtime()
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

    override fun onInterrupt() {
        // Nothing sensitive held in memory.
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
