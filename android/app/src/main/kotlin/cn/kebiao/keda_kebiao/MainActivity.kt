package cn.kebiao.keda_kebiao

import android.content.Context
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

    /**
     * When a new APK is installed over an older build on Android, stale Impeller/SkSL
     * shader binaries in cacheDir/codeCacheDir can cause a blank grey screen until
     * app data is cleared. Clearing ONLY cache dirs on APK update fixes this while
     * preserving the user's SharedPreferences login state & timetable data.
     */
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
    }
}
