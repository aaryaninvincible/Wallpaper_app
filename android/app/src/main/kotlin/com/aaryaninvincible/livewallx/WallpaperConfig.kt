package com.aaryaninvincible.livewallx

import android.content.Context
import android.content.SharedPreferences

class WallpaperConfig(context: Context) {
    private val prefs: SharedPreferences = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    companion object {
        private const val PREFS_NAME = "LiveWallXPrefs"
        
        const val KEY_TYPE = "wallpaper_type" // "image", "video", "gif", "solid"
        const val KEY_PATH = "wallpaper_path"
        const val KEY_BLUR = "blur_radius" // 0 to 100
        const val KEY_RIPPLE = "ripple_enabled" // boolean
        const val KEY_EFFECT = "effect_type" // "none", "rain", "snow", "fireflies", "matrix"
        const val KEY_SPEED = "playback_speed" // float (0.5 to 2.0)
        const val KEY_MUTED = "is_muted" // boolean
        const val KEY_SCALE = "scale_type" // "fill", "fit", "center"
        const val KEY_RIPPLE_DAMPING = "ripple_damping" // 0.90 to 0.99
        const val KEY_RIPPLE_STRENGTH = "ripple_strength" // 1.0 to 10.0
    }

    var type: String
        get() = prefs.getString(KEY_TYPE, "solid") ?: "solid"
        set(value) = prefs.edit().putString(KEY_TYPE, value).apply()

    var path: String
        get() = prefs.getString(KEY_PATH, "") ?: ""
        set(value) = prefs.edit().putString(KEY_PATH, value).apply()

    var blurRadius: Int
        get() = prefs.getInt(KEY_BLUR, 0)
        set(value) = prefs.edit().putInt(KEY_BLUR, value).apply()

    var rippleEnabled: Boolean
        get() = prefs.getBoolean(KEY_RIPPLE, false)
        set(value) = prefs.edit().putBoolean(KEY_RIPPLE, value).apply()

    var effectType: String
        get() = prefs.getString(KEY_EFFECT, "none") ?: "none"
        set(value) = prefs.edit().putString(KEY_EFFECT, value).apply()

    var playbackSpeed: Float
        get() = prefs.getFloat(KEY_SPEED, 1.0f)
        set(value) = prefs.edit().putFloat(KEY_SPEED, value).apply()

    var isMuted: Boolean
        get() = prefs.getBoolean(KEY_MUTED, true)
        set(value) = prefs.edit().putBoolean(KEY_MUTED, value).apply()

    var scaleType: String
        get() = prefs.getString(KEY_SCALE, "fill") ?: "fill"
        set(value) = prefs.edit().putString(KEY_SCALE, value).apply()

    var rippleDamping: Float
        get() = prefs.getFloat(KEY_RIPPLE_DAMPING, 0.95f)
        set(value) = prefs.edit().putFloat(KEY_RIPPLE_DAMPING, value).apply()

    var rippleStrength: Float
        get() = prefs.getFloat(KEY_RIPPLE_STRENGTH, 5.0f)
        set(value) = prefs.edit().putFloat(KEY_RIPPLE_STRENGTH, value).apply()

    fun updateFromMap(map: Map<String, Any>) {
        val editor = prefs.edit()
        map[KEY_TYPE]?.let { editor.putString(KEY_TYPE, it.toString()) }
        map[KEY_PATH]?.let { editor.putString(KEY_PATH, it.toString()) }
        map[KEY_BLUR]?.let { editor.putInt(KEY_BLUR, (it as Number).toInt()) }
        map[KEY_RIPPLE]?.let { editor.putBoolean(KEY_RIPPLE, it as Boolean) }
        map[KEY_EFFECT]?.let { editor.putString(KEY_EFFECT, it.toString()) }
        map[KEY_SPEED]?.let { editor.putFloat(KEY_SPEED, (it as Number).toFloat()) }
        map[KEY_MUTED]?.let { editor.putBoolean(KEY_MUTED, it as Boolean) }
        map[KEY_SCALE]?.let { editor.putString(KEY_SCALE, it.toString()) }
        map[KEY_RIPPLE_DAMPING]?.let { editor.putFloat(KEY_RIPPLE_DAMPING, (it as Number).toFloat()) }
        map[KEY_RIPPLE_STRENGTH]?.let { editor.putFloat(KEY_RIPPLE_STRENGTH, (it as Number).toFloat()) }
        editor.apply()
    }
}
