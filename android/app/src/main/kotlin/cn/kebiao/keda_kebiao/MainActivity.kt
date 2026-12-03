package cn.kebiao.keda_kebiao

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        clearStaleCachesAfterApkUpdate()
        super.onCreate(savedInstanceState)
    }

    private fun clearStaleCachesAfterApkUpdate() {
        try {
            val prefs = getSharedPreferences("kebiao_native_meta", Context.MODE_PRIVATE)
            val info = packageManager.getPackageInfo(packageName, 0)
            val stamp = "${info.lastUpdateTime}_${if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else 0L}"
            val prev = prefs.getString("apk_stamp", null)
            if (prev != stamp) {
                deleteChildren(cacheDir)
                deleteChildren(codeCacheDir)
                prefs.edit().putString("apk_stamp", stamp).apply()
            }
        } catch (_: Exception) {
        }
    }

    private fun deleteChildren(dir: File?) {
        if (dir == null || !dir.exists()) return
        dir.listFiles()?.forEach { child ->
            try {
                child.deleteRecursively()
            } catch (_: Exception) {
            }
        }
    }

    private fun ensureNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < 33) return true
        val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        if (!granted) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1001)
        }
        return granted
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cn.kebiao/widgets")
            .setMethodCallHandler { call, result ->
                if (call.method == "refresh") {
                    NextClassWidget.updateAll(this)
                    TodayWidget.updateAll(this)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cn.kebiao/alarms")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "reschedule" -> {
                        val map = ClassAlarmScheduler.reschedule(this)
                        result.success(map)
                    }
                    "requestPermission" -> {
                        result.success(ensureNotificationPermission())
                    }
                    "testRemind" -> {
                        ensureNotificationPermission()
                        val isWake = call.argument<Boolean>("isWake") ?: false
                        ClassAlarmScheduler.postNotification(
                            this,
                            isWake = isWake,
                            courseName = if (isWake) "早课叫醒测试" else "上课提醒测试",
                            location = "通知通道正常",
                            classTime = "现在"
                        )
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
