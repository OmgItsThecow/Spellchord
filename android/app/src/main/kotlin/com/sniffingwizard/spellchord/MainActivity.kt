package com.sniffingwizard.spellchord

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var pendingApkPath: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.sniffingwizard.spellchord/updater"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isLowRamDevice" -> {
                    val am = getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
                    val memInfo = ActivityManager.MemoryInfo()
                    am?.getMemoryInfo(memInfo)
                    val isLowRam = (am?.isLowRamDevice == true) ||
                        memInfo.lowMemory ||
                        (memInfo.totalMem in 1L..(3L * 1024L * 1024L * 1024L))
                    result.success(isLowRam)
                }
                "isAppInstalled" -> {
                    val pkg = call.argument<String>("packageName")
                    if (pkg.isNullOrBlank()) {
                        result.success(false)
                    } else {
                        val installed = try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                packageManager.getPackageInfo(
                                    pkg,
                                    PackageManager.PackageInfoFlags.of(0)
                                )
                            } else {
                                @Suppress("DEPRECATION")
                                packageManager.getPackageInfo(pkg, 0)
                            }
                            true
                        } catch (_: Exception) {
                            false
                        }
                        result.success(installed)
                    }
                }
                "getCacheDir" -> {
                    result.success(cacheDir.absolutePath)
                }
                "openUrl" -> {
                    val url = call.argument<String>("url")
                    if (url != null) {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                        startActivity(intent)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
                "installApk" -> {
                    val path = call.argument<String>("path")
                    if (path == null) {
                        result.success("error:missing_path")
                        return@setMethodCallHandler
                    }
                    try {
                        val sourceFile = File(path)
                        if (!sourceFile.exists() || sourceFile.length() == 0L) {
                            result.success("error:missing_file")
                            return@setMethodCallHandler
                        }

                        val apkFile = if (sourceFile.parentFile?.canonicalPath == cacheDir.canonicalPath) {
                            sourceFile
                        } else {
                            val target = File(cacheDir, "Spellchord-Android.apk")
                            sourceFile.copyTo(target, overwrite = true)
                            target
                        }

                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            pendingApkPath = apkFile.absolutePath
                            val settingsIntent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(settingsIntent)
                            result.success("needs_permission")
                            return@setMethodCallHandler
                        }

                        launchApkInstaller(apkFile)
                        result.success("ok")
                    } catch (e: Exception) {
                        result.success("error:${e.message ?: e.javaClass.simpleName}")
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        val path = pendingApkPath
        if (path != null &&
            (Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                packageManager.canRequestPackageInstalls())
        ) {
            pendingApkPath = null
            val apkFile = File(path)
            if (apkFile.exists()) {
                try {
                    launchApkInstaller(apkFile)
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun launchApkInstaller(apkFile: File) {
        val uri = FileProvider.getUriForFile(
            this,
            "${applicationContext.packageName}.fileprovider",
            apkFile
        )
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }
}
