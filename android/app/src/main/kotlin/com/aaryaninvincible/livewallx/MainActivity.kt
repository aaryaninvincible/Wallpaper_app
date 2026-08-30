package com.aaryaninvincible.livewallx

import android.app.WallpaperManager
import android.content.ComponentName
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.aaryaninvincible.livewallx/wallpaper"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "setWallpaperConfig" -> {
                    val map = call.arguments as? Map<String, Any>
                    if (map != null) {
                        val config = WallpaperConfig(this)
                        config.updateFromMap(map)
                        
                        // Send broadcast update
                        val intent = Intent("com.aaryaninvincible.livewallx.UPDATE_SETTINGS")
                        intent.setPackage(packageName)
                        sendBroadcast(intent)
                        result.success(true)
                    } else {
                        result.error("INVALID_ARGUMENTS", "Arguments map is null", null)
                    }
                }
                
                "activateLiveWallpaper" -> {
                    try {
                        val intent = Intent(WallpaperManager.ACTION_CHANGE_LIVE_WALLPAPER).apply {
                            putExtra(WallpaperManager.EXTRA_LIVE_WALLPAPER_COMPONENT, 
                                ComponentName(this@MainActivity, LiveWallpaperService::class.java))
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("ACTIVATE_FAILED", e.message, null)
                    }
                }
                
                "isLiveWallpaperActive" -> {
                    val wpm = WallpaperManager.getInstance(this)
                    val info = wpm.wallpaperInfo
                    val isActive = info != null && 
                                   info.packageName == packageName && 
                                   info.serviceName == LiveWallpaperService::class.java.name
                    result.success(isActive)
                }

                "setStaticWallpaper" -> {
                    val path = call.argument<String>("path")
                    val location = call.argument<String>("location")
                    if (path != null && location != null) {
                        val success = setStaticWallpaper(this, path, location)
                        result.success(success)
                    } else {
                        result.error("INVALID_ARGUMENTS", "Path or location is null", null)
                    }
                }

                "saveToGallery" -> {
                    val path = call.argument<String>("path")
                    val mimeType = call.argument<String>("mimeType")
                    if (path != null && mimeType != null) {
                        val saved = saveToGallery(this, path, mimeType)
                        result.success(saved)
                    } else {
                        result.error("INVALID_ARGUMENTS", "Path or mimeType is null", null)
                    }
                }
                
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun setStaticWallpaper(context: Context, filePath: String, location: String): Boolean {
        val file = File(filePath)
        if (!file.exists()) return false
        val wpm = WallpaperManager.getInstance(context)
        return try {
            val bitmap = BitmapFactory.decodeFile(file.absolutePath) ?: return false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                val flag = when (location) {
                    "home" -> WallpaperManager.FLAG_SYSTEM
                    "lock" -> WallpaperManager.FLAG_LOCK
                    else -> WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK
                }
                wpm.setBitmap(bitmap, null, true, flag)
            } else {
                wpm.setBitmap(bitmap)
            }
            true
        } catch (e: Exception) {
            e.printStackTrace()
            false
        }
    }

    private fun saveToGallery(context: Context, filePath: String, mimeType: String): Boolean {
        val file = File(filePath)
        if (!file.exists()) return false

        val resolver = context.contentResolver
        val contentValues = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, file.name)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val relativePath = if (mimeType.startsWith("video")) {
                    Environment.DIRECTORY_MOVIES + "/LiveWallX"
                } else {
                    Environment.DIRECTORY_PICTURES + "/LiveWallX"
                }
                put(MediaStore.MediaColumns.RELATIVE_PATH, relativePath)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        }

        val collectionUri = if (mimeType.startsWith("video")) {
            MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        } else {
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        }

        val uri = resolver.insert(collectionUri, contentValues) ?: return false
        return try {
            resolver.openOutputStream(uri).use { output ->
                file.inputStream().use { input ->
                    input.copyTo(output!!)
                }
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                contentValues.clear()
                contentValues.put(MediaStore.MediaColumns.IS_PENDING, 0)
                resolver.update(uri, contentValues, null, null)
            }
            true
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            e.printStackTrace()
            false
        }
    }
}
