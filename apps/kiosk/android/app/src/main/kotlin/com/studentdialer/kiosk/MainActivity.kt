package com.studentdialer.kiosk

import android.app.ActivityManager
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import android.media.ToneGenerator
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var tone: ToneGenerator? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sd/kiosk").setMethodCallHandler { call, result ->
            when (call.method) {
                "enable" -> result.success(enableLockTask())
                "isActive" -> result.success(isLocked())
                "ringback" -> {
                    ringback(call.arguments as? Boolean ?: false)
                    result.success(null)
                }
                "volume" -> {
                    val up = call.arguments as? Boolean ?: true
                    (getSystemService(Context.AUDIO_SERVICE) as AudioManager).adjustStreamVolume(
                        AudioManager.STREAM_VOICE_CALL,
                        if (up) AudioManager.ADJUST_RAISE else AudioManager.ADJUST_LOWER,
                        AudioManager.FLAG_SHOW_UI,
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * As Device Owner: always-on home screen (survives reboots), mic and camera granted with
     * no prompt a student could deny for good, then pin the app. Otherwise the tablet runs unlocked.
     */
    private fun enableLockTask(): Boolean {
        val dpm = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
        if (!dpm.isDeviceOwnerApp(packageName)) return false
        val admin = ComponentName(this, KioskAdminReceiver::class.java)
        val home = IntentFilter(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
            addCategory(Intent.CATEGORY_DEFAULT)
        }
        dpm.addPersistentPreferredActivity(admin, home, ComponentName(this, MainActivity::class.java))
        for (p in listOf(Manifest.permission.CAMERA, Manifest.permission.RECORD_AUDIO)) {
            dpm.setPermissionGrantState(admin, packageName, p, DevicePolicyManager.PERMISSION_GRANT_STATE_GRANTED)
        }
        dpm.setLockTaskPackages(admin, arrayOf(packageName))
        if (!isLocked()) startLockTask()
        return true
    }

    /** The standard "phone is ringing" tone while the parent's phone rings; no audio file needed. */
    private fun ringback(on: Boolean) {
        tone?.release()
        tone = null
        if (on) {
            tone = try {
                ToneGenerator(AudioManager.STREAM_VOICE_CALL, 80).apply { startTone(ToneGenerator.TONE_SUP_RINGTONE) }
            } catch (_: RuntimeException) {
                null // no tone on this device; the call still works
            }
        }
    }

    override fun onDestroy() {
        ringback(false)
        super.onDestroy()
    }

    private fun isLocked(): Boolean {
        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        return am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
    }
}
