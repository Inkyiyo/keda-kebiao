package cn.kebiao.keda_kebiao

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterActivity() {

    private var pendingSaveResult: MethodChannel.Result? = null
    private var pendingSaveContent: String? = null

    private companion object {
        const val REQ_SAVE_TEXT = 4201
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        clearStaleCachesAfterApkUpdate()
        super.onCreate(savedInstanceState)
    }

    override fun onResume() {
        super.onResume()
        ClassAlarmScheduler.appForeground = true
        ClassAlarmScheduler.syncSystemWake(this)
    }

    override fun onPause() {
        ClassAlarmScheduler.appForeground = false
        super.onPause()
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
                    "testSystemAlarm" -> {
                        val msg = ClassAlarmScheduler.testSystemAlarm(this)
                        result.success(msg)
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url") ?: ""
                        val ok = try {
                            if (url.isNotEmpty()) {
                                val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(intent)
                                true
                            } else {
                                false
                            }
                        } catch (_: Exception) {
                            false
                        }
                        result.success(ok)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cn.kebiao/updater")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "downloadDir" -> {
                        val dir = File(cacheDir, "updates")
                        if (!dir.exists()) dir.mkdirs()
                        result.success(dir.absolutePath)
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path") ?: ""
                        result.success(installApk(path))
                    }
                    "saveText" -> {
                        if (pendingSaveResult != null) {
                            result.error("busy", "另一个导出正在进行", null)
                        } else {
                            pendingSaveResult = result
                            pendingSaveContent = call.argument<String>("content") ?: ""
                            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "text/plain"
                                putExtra(
                                    Intent.EXTRA_TITLE,
                                    call.argument<String>("name") ?: "kebiao-diag.txt"
                                )
                            }
                            try {
                                @Suppress("DEPRECATION")
                                startActivityForResult(intent, REQ_SAVE_TEXT)
                            } catch (e: Exception) {
                                pendingSaveResult = null
                                pendingSaveContent = null
                                result.error("no_picker", "无法打开文件选择器：${e.message}", null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun installApk(path: String): String {
        val file = File(path)
        if (!file.exists()) return "missing"
        // Refuse packages that cannot overlay-install (different package name
        // or signer): the system installer would reject them anyway, with a
        // vaguer message.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            try {
                val archive = packageManager.getPackageArchiveInfo(
                    path, PackageManager.GET_SIGNING_CERTIFICATES
                )
                if (archive == null || archive.packageName != packageName) {
                    return "signatureMismatch"
                }
                val current = packageManager.getPackageInfo(
                    packageName, PackageManager.GET_SIGNING_CERTIFICATES
                )
                val a = archive.signingInfo?.apkContentsSigners?.firstOrNull()
                val b = current.signingInfo?.apkContentsSigners?.firstOrNull()
                if (a != null && b != null) {
                    val da = MessageDigest.getInstance("SHA-256").digest(a.toByteArray())
                    val db = MessageDigest.getInstance("SHA-256").digest(b.toByteArray())
                    if (!da.contentEquals(db)) return "signatureMismatch"
                }
            } catch (_: Exception) {
            }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            return try {
                val intent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName")
                ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                startActivity(intent)
                "needPermission"
            } catch (_: Exception) {
                "error:无法打开安装权限设置"
            }
        }
        return try {
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            "started"
        } catch (e: Exception) {
            "error:${e.message}"
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_SAVE_TEXT) return
        val pending = pendingSaveResult ?: return
        pendingSaveResult = null
        val content = pendingSaveContent ?: ""
        pendingSaveContent = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pending.success(false)
            return
        }
        try {
            contentResolver.openOutputStream(uri)?.use { out ->
                out.write(content.toByteArray(Charsets.UTF_8))
            }
            pending.success(true)
        } catch (e: Exception) {
            pending.error("write_failed", "写入文件失败：${e.message}", null)
        }
    }
}
