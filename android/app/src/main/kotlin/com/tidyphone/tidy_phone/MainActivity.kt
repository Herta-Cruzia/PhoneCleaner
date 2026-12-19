package com.tidyphone.tidy_phone

import android.app.AppOpsManager
import android.app.usage.StorageStatsManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Process
import android.os.StatFs
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tidy/device")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "storageInfo" -> result.success(storageInfo())
                        "hasUsageAccess" -> result.success(hasUsageAccess())
                        "openUsageSettings" -> {
                            startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            result.success(null)
                        }
                        "listApps" -> {
                            val days = call.argument<Int>("days") ?: 90
                            Thread {
                                try {
                                    val apps = listApps(days)
                                    runOnUiThread { result.success(apps) }
                                } catch (e: Exception) {
                                    runOnUiThread { result.error("apps", e.message, null) }
                                }
                            }.start()
                        }
                        "uninstall" -> {
                            val pkg = call.argument<String>("package")
                            if (pkg == null) {
                                result.error("args", "package missing", null)
                            } else {
                                val i = Intent(Intent.ACTION_DELETE, Uri.parse("package:$pkg"))
                                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(i)
                                result.success(null)
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("native", e.message, null)
                }
            }
    }

    private fun storageInfo(): Map<String, Long> {
        val stat = StatFs(Environment.getExternalStorageDirectory().path)
        return mapOf("total" to stat.totalBytes, "free" to stat.availableBytes)
    }

    private fun hasUsageAccess(): Boolean {
        val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= 29) {
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        } else {
            @Suppress("DEPRECATION")
            ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    // Returns launchable, non-system apps with last-used time (0 = no use recorded in the window).
    private fun listApps(days: Int): List<Map<String, Any?>> {
        val pm = packageManager
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val end = System.currentTimeMillis()
        val windowDays = maxOf(days, 365)
        val begin = end - windowDays * 24L * 3600L * 1000L
        val lastUsed = HashMap<String, Long>()
        for (s in usm.queryUsageStats(UsageStatsManager.INTERVAL_BEST, begin, end)) {
            val prev = lastUsed[s.packageName] ?: 0L
            if (s.lastTimeUsed > prev) lastUsed[s.packageName] = s.lastTimeUsed
        }
        val storage = getSystemService(Context.STORAGE_STATS_SERVICE) as StorageStatsManager
        val launch = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val out = ArrayList<Map<String, Any?>>()
        for (ri in pm.queryIntentActivities(launch, 0)) {
            val info = ri.activityInfo.applicationInfo
            val pkg = info.packageName
            if (pkg == packageName) continue
            val isSystem = (info.flags and ApplicationInfo.FLAG_SYSTEM) != 0 &&
                (info.flags and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) == 0
            if (isSystem) continue
            var size = 0L
            try {
                val st = storage.queryStatsForPackage(info.storageUuid, pkg, Process.myUserHandle())
                size = st.appBytes + st.dataBytes + st.cacheBytes
            } catch (_: Exception) {
            }
            val installed = try { pm.getPackageInfo(pkg, 0).firstInstallTime } catch (_: Exception) { 0L }
            out.add(
                mapOf(
                    "package" to pkg,
                    "label" to pm.getApplicationLabel(info).toString(),
                    "lastUsed" to (lastUsed[pkg] ?: 0L),
                    "installed" to installed,
                    "size" to size
                )
            )
        }
        return out
    }
}
