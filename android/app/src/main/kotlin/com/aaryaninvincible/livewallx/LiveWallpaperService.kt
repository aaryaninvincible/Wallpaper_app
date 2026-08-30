package com.aaryaninvincible.livewallx

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.*
import android.media.ThumbnailUtils
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.service.wallpaper.WallpaperService
import android.view.MotionEvent
import android.view.SurfaceHolder
import androidx.media3.common.MediaItem
import androidx.media3.common.Player
import androidx.media3.common.C
import androidx.media3.exoplayer.ExoPlayer
import java.io.File
import kotlin.math.sin
import kotlin.math.cos
import kotlin.math.sqrt
import java.util.Random

class LiveWallpaperService : WallpaperService() {

    override fun onCreateEngine(): Engine {
        return LiveWallpaperEngine()
    }

    inner class LiveWallpaperEngine : Engine() {
        private var config = WallpaperConfig(this@LiveWallpaperService)
        private var player: ExoPlayer? = null
        private var isVisible = false

        // Drawing / Animation Thread
        private var renderHandler: Handler? = null
        private var renderThread: HandlerThread? = null

        // Image wallpaper assets
        private var baseBitmap: Bitmap? = null
        private var blurredBitmap: Bitmap? = null
        private var scaledBitmap: Bitmap? = null
        
        // Water Ripple Physics Simulation (Grid size: 40 x 80)
        private val RIPPLE_COLS = 40
        private val RIPPLE_ROWS = 80
        private var rippleWidth = 0
        private var rippleHeight = 0
        private var heights1 = FloatArray((RIPPLE_COLS + 2) * (RIPPLE_ROWS + 2))
        private var heights2 = FloatArray((RIPPLE_COLS + 2) * (RIPPLE_ROWS + 2))
        private var meshVertices = FloatArray((RIPPLE_COLS + 1) * (RIPPLE_ROWS + 1) * 2)
        private var meshOrigVertices = FloatArray((RIPPLE_COLS + 1) * (RIPPLE_ROWS + 1) * 2)
        private var rippleActive = false

        // Particle System
        private val particles = ArrayList<Particle>()
        private val random = Random()
        private var lastTime = System.currentTimeMillis()

        // Screen Dimensions
        private var screenWidth = 0
        private var screenHeight = 0

        // Broadcast Receiver for configuration updates
        private val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action == "com.aaryaninvincible.livewallx.UPDATE_SETTINGS") {
                    renderHandler?.post {
                        reloadSettings()
                    }
                }
            }
        }

        private val renderRunnable = object : Runnable {
            override fun run() {
                if (!isVisible) return
                drawFrame()
                
                // Reschedule only if animation is still needed!
                val stillNeedsLoop = config.type == "image" && (config.effectType != "none" || (config.rippleEnabled && rippleActive))
                if (stillNeedsLoop) {
                    renderHandler?.postDelayed(this, 16) // Target 60 FPS
                }
            }
        }

        private fun updateRenderLoop() {
            renderHandler?.removeCallbacks(renderRunnable)
            if (!isVisible) return
            
            val needsLoop = config.type == "image" && (config.effectType != "none" || (config.rippleEnabled && rippleActive))
            
            if (needsLoop) {
                lastTime = System.currentTimeMillis()
                renderHandler?.post(renderRunnable)
            } else if (config.type == "image") {
                // If it is static image, render exactly ONE frame and stop!
                drawFrameSingle()
            }
        }

        override fun onCreate(surfaceHolder: SurfaceHolder?) {
            super.onCreate(surfaceHolder)
            
            // Start render thread
            renderThread = HandlerThread("WallpaperRenderThread").apply { start() }
            renderHandler = Handler(renderThread!!.looper)

            // Register configuration update receiver
            val filter = IntentFilter("com.aaryaninvincible.livewallx.UPDATE_SETTINGS")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(receiver, filter, RECEIVER_EXPORTED)
            } else {
                registerReceiver(receiver, filter)
            }

            // Enable touch events for interactive ripples
            setTouchEventsEnabled(true)
        }

        override fun onDestroy() {
            super.onDestroy()
            unregisterReceiver(receiver)
            releasePlayer()
            renderThread?.quitSafely()
            baseBitmap?.recycle()
            blurredBitmap?.recycle()
            scaledBitmap?.recycle()
        }

        override fun onVisibilityChanged(visible: Boolean) {
            this.isVisible = visible
            if (visible) {
                player?.play()
                updateRenderLoop()
            } else {
                player?.pause()
                renderHandler?.removeCallbacks(renderRunnable)
            }
        }

        override fun onSurfaceCreated(holder: SurfaceHolder?) {
            super.onSurfaceCreated(holder)
            renderHandler?.post {
                reloadSettings()
            }
        }

        override fun onSurfaceChanged(holder: SurfaceHolder?, format: Int, width: Int, height: Int) {
            super.onSurfaceChanged(holder, format, width, height)
            screenWidth = width
            screenHeight = height
            renderHandler?.post {
                setupMesh()
                setupScaledBitmap()
                setupParticles()
                updateRenderLoop()
            }
        }

        override fun onSurfaceDestroyed(holder: SurfaceHolder?) {
            super.onSurfaceDestroyed(holder)
            renderHandler?.removeCallbacks(renderRunnable)
            releasePlayer()
        }

        override fun onTouchEvent(event: MotionEvent?) {
            super.onTouchEvent(event)
            if (event == null) return
            
            if (config.type == "image" && config.rippleEnabled) {
                val action = event.actionMasked
                if (action == MotionEvent.ACTION_DOWN || action == MotionEvent.ACTION_MOVE || action == MotionEvent.ACTION_POINTER_DOWN) {
                    val pointerCount = event.pointerCount
                    renderHandler?.post {
                        for (i in 0 until pointerCount) {
                            val tx = event.getX(i)
                            val ty = event.getY(i)
                            splash(tx, ty, config.rippleStrength * 10f)
                        }
                        
                        // Restart render loop for active ripple animation
                        rippleActive = true
                        updateRenderLoop()
                    }
                }
            }
        }

        private fun reloadSettings() {
            config = WallpaperConfig(this@LiveWallpaperService)
            
            if (config.type == "video") {
                // Shut down image elements
                baseBitmap?.recycle()
                baseBitmap = null
                blurredBitmap?.recycle()
                blurredBitmap = null
                scaledBitmap?.recycle()
                scaledBitmap = null
                
                initVideoPlayer()
            } else {
                // Shut down video elements
                releasePlayer()
                
                loadImageWallpaper()
            }
            
            setupParticles()
            updateRenderLoop()
        }

        private fun initVideoPlayer() {
            releasePlayer()
            
            val videoFile = File(config.path)
            if (!videoFile.exists()) {
                // If the selected file doesn't exist, show fallback static solid color
                return
            }

            try {
                val mainHandler = Handler(Looper.getMainLooper())
                mainHandler.post {
                    if (surfaceHolder == null || surfaceHolder.surface == null) return@post
                    
                    val exoPlayer = ExoPlayer.Builder(this@LiveWallpaperService).build().apply {
                        repeatMode = Player.REPEAT_MODE_ALL
                        volume = if (config.isMuted) 0f else 1.0f
                        setPlaybackSpeed(config.playbackSpeed)
                        
                        // Prevent stretching by setting scaling mode based on scaleType
                        val mode = when (config.scaleType) {
                            "fit" -> C.VIDEO_SCALING_MODE_SCALE_TO_FIT
                            else -> C.VIDEO_SCALING_MODE_SCALE_TO_FIT_WITH_CROPPING // "fill" or default
                        }
                        videoScalingMode = mode
                        
                        val mediaItem = MediaItem.fromUri(Uri.fromFile(videoFile))
                        setMediaItem(mediaItem)
                        prepare()
                        setVideoSurface(surfaceHolder.surface)
                        
                        if (isVisible) {
                            play()
                        }
                    }
                    player = exoPlayer
                }
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }

        private fun releasePlayer() {
            val p = player
            player = null
            if (p != null) {
                Handler(Looper.getMainLooper()).post {
                    p.stop()
                    p.release()
                }
            }
        }

        private fun loadImageWallpaper() {
            val imgFile = File(config.path)
            if (!imgFile.exists()) {
                baseBitmap = null
                blurredBitmap = null
                scaledBitmap = null
                return
            }

            try {
                // Load original image
                val options = BitmapFactory.Options().apply {
                    inPreferredConfig = Bitmap.Config.ARGB_8888
                }
                val original = BitmapFactory.decodeFile(imgFile.absolutePath, options) ?: return
                
                baseBitmap = original

                // Apply blur if requested
                val radius = config.blurRadius
                if (radius > 0) {
                    blurredBitmap = stackBlur(original, radius)
                } else {
                    blurredBitmap = original
                }

                setupScaledBitmap()
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }

        private fun setupScaledBitmap() {
            val bmp = blurredBitmap ?: baseBitmap ?: return
            if (screenWidth <= 0 || screenHeight <= 0) return

            scaledBitmap?.recycle()
            scaledBitmap = null

            try {
                val scaleX = screenWidth.toFloat() / bmp.width
                val scaleY = screenHeight.toFloat() / bmp.height
                
                val result = Bitmap.createBitmap(screenWidth, screenHeight, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(result)
                canvas.drawColor(Color.BLACK)
                
                val matrix = Matrix()
                if (config.scaleType == "stretch") {
                    matrix.postScale(scaleX, scaleY)
                } else {
                    val scale = when (config.scaleType) {
                        "fit" -> Math.min(scaleX, scaleY)
                        "center" -> 1.0f
                        else -> Math.max(scaleX, scaleY) // "fill"
                    }
                    val finalW = bmp.width * scale
                    val finalH = bmp.height * scale
                    matrix.postScale(scale, scale)
                    val left = (screenWidth - finalW) / 2f
                    val top = (screenHeight - finalH) / 2f
                    matrix.postTranslate(left, top)
                }
                
                canvas.drawBitmap(bmp, matrix, Paint(Paint.FILTER_BITMAP_FLAG))
                scaledBitmap = result
            } catch (e: Throwable) {
                e.printStackTrace()
            }
        }

        // Ripple Mesh setup
        private fun setupMesh() {
            if (screenWidth <= 0 || screenHeight <= 0) return

            val wCount = RIPPLE_COLS + 1
            val hCount = RIPPLE_ROWS + 1
            
            var index = 0
            for (y in 0 until hCount) {
                val fy = screenHeight * y.toFloat() / RIPPLE_ROWS
                for (x in 0 until wCount) {
                    val fx = screenWidth * x.toFloat() / RIPPLE_COLS
                    meshOrigVertices[index] = fx
                    meshOrigVertices[index + 1] = fy
                    meshVertices[index] = fx
                    meshVertices[index + 1] = fy
                    index += 2
                }
            }

            // Reset Heights
            heights1 = FloatArray((RIPPLE_COLS + 2) * (RIPPLE_ROWS + 2))
            heights2 = FloatArray((RIPPLE_COLS + 2) * (RIPPLE_ROWS + 2))
            rippleActive = false
        }

        private fun splash(x: Float, y: Float, strength: Float) {
            if (screenWidth <= 0 || screenHeight <= 0) return
            
            // Map screen coords to grid index
            val gx = (x / screenWidth * RIPPLE_COLS).toInt()
            val gy = (y / screenHeight * RIPPLE_ROWS).toInt()
            
            if (gx in 1 until RIPPLE_COLS && gy in 1 until RIPPLE_ROWS) {
                // Put energy in a small radius around the touch point
                val radius = 2
                for (i in -radius..radius) {
                    for (j in -radius..radius) {
                        val cx = gx + i
                        val cy = gy + j
                        if (cx in 1 until RIPPLE_COLS && cy in 1 until RIPPLE_ROWS) {
                            val dist = sqrt((i * i + j * j).toFloat())
                            if (dist <= radius) {
                                val falloff = 1f - (dist / radius)
                                val idx = cy * (RIPPLE_COLS + 2) + cx
                                heights1[idx] -= strength * falloff
                            }
                        }
                    }
                }
                rippleActive = true
            }
        }

        private fun updateRipplePhysics() {
            if (!rippleActive) return
            
            val damping = config.rippleDamping
            var hasEnergy = false
            val widthStride = RIPPLE_COLS + 2

            // Wave Equation Solver
            for (y in 1..RIPPLE_ROWS) {
                val rowIdx = y * widthStride
                val prevRowIdx = (y - 1) * widthStride
                val nextRowIdx = (y + 1) * widthStride
                
                for (x in 1..RIPPLE_COLS) {
                    val idx = rowIdx + x
                    
                    // wave formula
                    val height = (heights1[idx - 1] + 
                                  heights1[idx + 1] + 
                                  heights1[prevRowIdx + x] + 
                                  heights1[nextRowIdx + x]) / 2f - heights2[idx]
                    
                    heights2[idx] = height * damping

                    if (Math.abs(heights2[idx]) > 0.05f) {
                        hasEnergy = true
                    }
                }
            }

            // Swap buffers
            val temp = heights1
            heights1 = heights2
            heights2 = temp

            rippleActive = hasEnergy

            if (!rippleActive) {
                // If there's no energy left, reset grid to flat
                heights1.fill(0f)
                heights2.fill(0f)
            }
        }

        private fun deformMesh() {
            if (screenWidth <= 0 || screenHeight <= 0) return
            
            val wStride = RIPPLE_COLS + 2
            var index = 0
            
            for (y in 0..RIPPLE_ROWS) {
                for (x in 0..RIPPLE_COLS) {
                    // Coordinates of vertices in the mesh
                    val origX = meshOrigVertices[index]
                    val origY = meshOrigVertices[index + 1]
                    
                    // Standard boundaries
                    if (x in 1 until RIPPLE_COLS && y in 1 until RIPPLE_ROWS) {
                        // Refraction mapping
                        val idx = y * wStride + x
                        
                        // Height differences around the vertex
                        val dx = heights1[idx - 1] - heights1[idx + 1]
                        val dy = heights1[idx - wStride] - heights1[idx + wStride]
                        
                        // Offset vertices relative to height derivative (refraction simulation)
                        val refractiveStrength = 2.0f
                        meshVertices[index] = origX + dx * refractiveStrength
                        meshVertices[index + 1] = origY + dy * refractiveStrength
                    } else {
                        meshVertices[index] = origX
                        meshVertices[index + 1] = origY
                    }
                    index += 2
                }
            }
        }

        // Particle systems initialization
        private fun setupParticles() {
            particles.clear()
            val count = when (config.effectType) {
                "rain" -> 120
                "snow" -> 80
                "fireflies" -> 40
                "matrix" -> 30
                else -> 0
            }
            if (count > 0 && screenWidth > 0 && screenHeight > 0) {
                for (i in 0 until count) {
                    particles.add(Particle(config.effectType, screenWidth, screenHeight))
                }
            }
        }

        private fun drawFrameSingle() {
            val holder = surfaceHolder ?: return
            var canvas: Canvas? = null
            try {
                canvas = holder.lockCanvas()
                if (canvas != null) {
                    val bitmap = scaledBitmap
                    if (bitmap != null) {
                        canvas.drawBitmap(bitmap, 0f, 0f, null)
                    } else {
                        canvas.drawColor(Color.BLACK)
                    }
                }
            } catch (e: Exception) {
                e.printStackTrace()
            } finally {
                if (canvas != null) {
                    try {
                        holder.unlockCanvasAndPost(canvas)
                    } catch (e: Exception) {
                        e.printStackTrace()
                    }
                }
            }
        }

        // Render loop frame drawing
        private fun drawFrame() {
            val holder = surfaceHolder ?: return
            var canvas: Canvas? = null
            try {
                canvas = holder.lockCanvas()
                if (canvas != null) {
                    val now = System.currentTimeMillis()
                    var dt = (now - lastTime) / 1000f
                    if (dt <= 0f || dt > 0.1f) dt = 0.016f
                    lastTime = now

                    if (config.type == "image") {
                        val bitmap = scaledBitmap
                        if (bitmap != null) {
                            if (config.rippleEnabled && rippleActive) {
                                updateRipplePhysics()
                                deformMesh()
                                canvas.drawBitmapMesh(bitmap, RIPPLE_COLS, RIPPLE_ROWS, meshVertices, 0, null, 0, null)
                            } else {
                                canvas.drawBitmap(bitmap, 0f, 0f, null)
                            }
                        } else {
                            canvas.drawColor(Color.BLACK)
                        }
                    } else {
                        // Video mode: ExoPlayer decodes and renders in hardware.
                        // We do not draw background or overlays here.
                        return
                    }

                    // Draw Particle Overlay effects
                    if (config.effectType != "none") {
                        val paint = Paint().apply { isAntiAlias = true }
                        for (p in particles) {
                            p.update(dt, screenWidth, screenHeight)
                            p.draw(canvas, paint)
                        }
                    }
                }
            } catch (e: Exception) {
                e.printStackTrace()
            } finally {
                if (canvas != null) {
                    try {
                        holder.unlockCanvasAndPost(canvas)
                    } catch (e: Exception) {
                        e.printStackTrace()
                    }
                }
            }
        }

        // High Performance Stack Blur in Pure Kotlin (Runs in O(N) pixel operations)
        private fun stackBlur(src: Bitmap, radius: Int): Bitmap {
            val w = src.width
            val h = src.height
            val pix = IntArray(w * h)
            src.getPixels(pix, 0, w, 0, 0, w, h)

            val wm = w - 1
            val hm = h - 1
            val wh = w * h
            val div = radius + radius + 1

            val r = IntArray(wh)
            val g = IntArray(wh)
            val b = IntArray(wh)
            var rsum: Int
            var gsum: Int
            var bsum: Int
            var x: Int
            var y: Int
            var i: Int
            var p: Int
            var yp: Int
            var yi: Int
            var yw: Int

            val vmin = IntArray(Math.max(w, h))
            val divsum = (div + 1) shr 1
            val divsum2 = divsum * divsum
            val dv = IntArray(256 * divsum2)
            for (j in 0 until 256 * divsum2) {
                dv[j] = j / divsum2
            }

            yi = 0
            yw = 0

            val stack = Array(div) { IntArray(3) }
            var stackpointer: Int
            var stackstart: Int
            var sir: IntArray
            var rbs: Int
            val r1 = radius + 1
            var routsum: Int
            var goutsum: Int
            var boutsum: Int
            var rinsum: Int
            var ginsum: Int
            var binsum: Int

            y = 0
            while (y < h) {
                bsum = 0
                gsum = bsum
                rsum = gsum
                boutsum = rsum
                goutsum = boutsum
                routsum = goutsum
                binsum = routsum
                ginsum = binsum
                rinsum = ginsum
                
                for (j in -radius..radius) {
                    p = pix[yi + Math.min(wm, Math.max(j, 0))]
                    sir = stack[j + radius]
                    sir[0] = (p and 0xff0000) shr 16
                    sir[1] = (p and 0x00ff00) shr 8
                    sir[2] = (p and 0x0000ff)
                    rbs = r1 - Math.abs(j)
                    rsum += sir[0] * rbs
                    gsum += sir[1] * rbs
                    bsum += sir[2] * rbs
                    if (j > 0) {
                        rinsum += sir[0]
                        ginsum += sir[1]
                        binsum += sir[2]
                    } else {
                        routsum += sir[0]
                        goutsum += sir[1]
                        boutsum += sir[2]
                    }
                }
                stackpointer = radius

                x = 0
                while (x < w) {
                    r[yi] = dv[rsum]
                    g[yi] = dv[gsum]
                    b[yi] = dv[bsum]

                    rsum -= routsum
                    gsum -= goutsum
                    bsum -= boutsum

                    stackstart = stackpointer - radius + div
                    sir = stack[stackstart % div]

                    routsum -= sir[0]
                    goutsum -= sir[1]
                    boutsum -= sir[2]

                    if (y == 0) {
                        vmin[x] = Math.min(x + radius + 1, wm)
                    }
                    p = pix[yw + vmin[x]]

                    sir[0] = (p and 0xff0000) shr 16
                    sir[1] = (p and 0x00ff00) shr 8
                    sir[2] = (p and 0x0000ff)

                    rinsum += sir[0]
                    ginsum += sir[1]
                    binsum += sir[2]

                    rsum += rinsum
                    gsum += ginsum
                    bsum += binsum

                    stackpointer = (stackpointer + 1) % div
                    sir = stack[stackpointer % div]

                    routsum += sir[0]
                    goutsum += sir[1]
                    boutsum += sir[2]

                    rinsum -= sir[0]
                    ginsum -= sir[1]
                    binsum -= sir[2]

                    yi++
                    x++
                }
                yw += w
                y++
            }

            x = 0
            while (x < w) {
                bsum = 0
                gsum = bsum
                rsum = gsum
                boutsum = rsum
                goutsum = boutsum
                routsum = goutsum
                binsum = routsum
                ginsum = binsum
                rinsum = ginsum
                yp = -radius * w
                for (j in -radius..radius) {
                    yi = Math.max(0, yp) + x
                    sir = stack[j + radius]
                    sir[0] = r[yi]
                    sir[1] = g[yi]
                    sir[2] = b[yi]
                    rbs = r1 - Math.abs(j)
                    rsum += r[yi] * rbs
                    gsum += g[yi] * rbs
                    bsum += b[yi] * rbs
                    if (j > 0) {
                        rinsum += sir[0]
                        ginsum += sir[1]
                        binsum += sir[2]
                    } else {
                        routsum += sir[0]
                        goutsum += sir[1]
                        boutsum += sir[2]
                    }
                    yp += w
                }
                yi = x
                stackpointer = radius
                y = 0
                while (y < h) {
                    pix[yi] = (-0x1000000 or (dv[rsum] shl 16) or (dv[gsum] shl 8) or dv[bsum])
                    rsum -= routsum
                    gsum -= goutsum
                    bsum -= boutsum

                    stackstart = stackpointer - radius + div
                    sir = stack[stackstart % div]

                    routsum -= sir[0]
                    goutsum -= sir[1]
                    boutsum -= sir[2]

                    if (x == 0) {
                        vmin[y] = Math.min(y + r1, hm) * w
                    }
                    p = x + vmin[y]

                    sir[0] = r[p]
                    sir[1] = g[p]
                    sir[2] = b[p]

                    rinsum += sir[0]
                    ginsum += sir[1]
                    binsum += sir[2]

                    rsum += rinsum
                    gsum += ginsum
                    bsum += binsum

                    stackpointer = (stackpointer + 1) % div
                    sir = stack[stackpointer]

                    routsum += sir[0]
                    goutsum += sir[1]
                    boutsum += sir[2]

                    rinsum -= sir[0]
                    ginsum -= sir[1]
                    binsum -= sir[2]

                    yi += w
                    y++
                }
                x++
            }

            val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            out.setPixels(pix, 0, w, 0, 0, w, h)
            return out
        }
    }

    // Particle Object containing styling/physics definitions
    class Particle(val type: String, width: Int, height: Int) {
        var x = 0f
        var y = 0f
        var vx = 0f
        var vy = 0f
        var size = 0f
        var alpha = 0f
        var speed = 0f
        var color = Color.WHITE
        private val random = Random()
        
        // Matrix / Nothing dot specific
        var character: String = ""
        private val chars = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZあいうえお".toCharArray()

        init {
            reset(width, height, true)
        }

        fun reset(width: Int, height: Int, initial: Boolean) {
            x = random.nextFloat() * width
            y = if (initial) random.nextFloat() * height else -20f
            size = random.nextFloat() * 8f + 2f
            
            when (type) {
                "rain" -> {
                    vx = -20f - random.nextFloat() * 30f
                    vy = 600f + random.nextFloat() * 400f
                    size = random.nextFloat() * 3f + 1f
                    alpha = 80f + random.nextFloat() * 100f
                    color = Color.argb(alpha.toInt(), 180, 210, 255)
                }
                "snow" -> {
                    vx = (random.nextFloat() - 0.5f) * 40f
                    vy = 80f + random.nextFloat() * 120f
                    size = random.nextFloat() * 6f + 3f
                    alpha = 100f + random.nextFloat() * 155f
                    color = Color.argb(alpha.toInt(), 255, 255, 255)
                }
                "fireflies" -> {
                    vx = (random.nextFloat() - 0.5f) * 60f
                    vy = -(40f + random.nextFloat() * 80f)
                    size = random.nextFloat() * 12f + 4f
                    alpha = 50f + random.nextFloat() * 150f
                    // Glassy warm orange or neon cyan/green color scheme
                    if (random.nextBoolean()) {
                        color = Color.argb(alpha.toInt(), 255, 220, 100) // Neon warm amber
                    } else {
                        color = Color.argb(alpha.toInt(), 100, 255, 220) // Nothing OS style red/dot accent
                    }
                }
                "matrix" -> {
                    vx = 0f
                    vy = 150f + random.nextFloat() * 200f
                    size = 18f + random.nextFloat() * 12f
                    alpha = 100f + random.nextFloat() * 155f
                    color = Color.argb(alpha.toInt(), 0, 255, 100) // Neon Matrix Green
                    character = chars[random.nextInt(chars.size)].toString()
                }
            }
        }

        fun update(dt: Float, width: Int, height: Int) {
            x += vx * dt
            y += vy * dt

            // Oscillating drift for fireflies
            if (type == "fireflies") {
                x += sin(y * 0.05f) * 0.8f
                // Slowly cycle alpha
                var currentAlpha = Color.alpha(color)
                currentAlpha += (random.nextInt(11) - 5)
                currentAlpha = Math.max(20, Math.min(240, currentAlpha))
                color = Color.argb(currentAlpha, Color.red(color), Color.green(color), Color.blue(color))
            }

            // Boundary wrap checks
            if (y > height + 20 || x < -20 || x > width + 20) {
                reset(width, height, false)
            }
        }

        fun draw(canvas: Canvas, paint: Paint) {
            paint.color = color
            
            when (type) {
                "rain" -> {
                    // Rain streaks
                    paint.strokeWidth = size
                    canvas.drawLine(x, y, x + vx * 0.05f, y + vy * 0.05f, paint)
                }
                "snow" -> {
                    // Soft snowy blurs
                    canvas.drawCircle(x, y, size, paint)
                }
                "fireflies" -> {
                    // Glowing firefly particles
                    paint.style = Paint.Style.FILL
                    canvas.drawCircle(x, y, size, paint)
                    // Glow ring
                    paint.color = Color.argb((Color.alpha(color) * 0.25f).toInt(), Color.red(color), Color.green(color), Color.blue(color))
                    canvas.drawCircle(x, y, size * 2.5f, paint)
                }
                "matrix" -> {
                    // Dot/characters
                    paint.textSize = size
                    paint.typeface = Typeface.MONOSPACE
                    canvas.drawText(character, x, y, paint)
                }
            }
        }
    }
}
