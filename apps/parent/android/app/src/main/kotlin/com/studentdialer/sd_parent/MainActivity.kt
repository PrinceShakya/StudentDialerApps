package com.studentdialer.sd_parent

import android.os.Build
import android.os.PowerManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var proximity: PowerManager.WakeLock? = null

    // During a call: show over the lock screen, keep the screen awake, and for audio calls
    // let the proximity sensor blank it at the ear. Never for the whole signed-in app.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sd/lockscreen")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setInCall" -> setInCall(call.arguments as? String) // call kind, null when none
                    "minimize" -> moveTaskToBack(true) // the call keeps running in its foreground service
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(null)
            }
    }

    private fun setInCall(kind: String?) {
        val on = kind != null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(on)
            setTurnScreenOn(on)
        } else {
            @Suppress("DEPRECATION")
            val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            @Suppress("DEPRECATION")
            if (on) window.addFlags(flags) else window.clearFlags(flags)
        }
        if (on) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }

        proximity?.let { if (it.isHeld) it.release() }
        proximity = null
        val pm = getSystemService(POWER_SERVICE) as PowerManager
        if (kind == "audio" && pm.isWakeLockLevelSupported(PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK)) {
            proximity = pm.newWakeLock(PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK, "sd_parent:call")
                .apply { acquire(3 * 60 * 60 * 1000L) } // safety cap; released when the call ends
        }
    }

    override fun onDestroy() {
        proximity?.let { if (it.isHeld) it.release() }
        super.onDestroy()
    }
}
