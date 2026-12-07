package com.infinex.hot60pro

import android.app.*
import android.content.*
import android.content.res.Configuration
import android.graphics.Point
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.*
import android.view.WindowManager
import rikka.shizuku.Shizuku
import java.io.BufferedWriter
import java.lang.reflect.Method
import kotlin.concurrent.thread
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.min

data class AimCfg(
    var weapon: String = "AR",
    var distance: String = "CLOSE",
    var fireX: Float = 0.86f,
    var fireY: Float = 0.80f,
    var crossX: Float = 0.5f,
    var crossY: Float = 0.40f,
    var radius: Float = 0.20f,
    var headLift: Float = 0.55f,
    var bodyLift: Float = 0.05f,
    var gain: Float = 0.92f,
    var maxStep: Float = 0.09f,
    var leadMs: Int = 85,
    var windowMs: Int = 500,
    var repeatMs: Int = 55,
    var deadzone: Float = 0.004f,
    var jumpLift: Float = 0.25f,
    var headChance: Int = 85
) {
    companion object {
        private const val P = "aim_cfg"

        fun load(c: Context): AimCfg {
            val p = c.getSharedPreferences(P, 0)
            return AimCfg(
                weapon = p.getString("w", "AR") ?: "AR",
                distance = p.getString("d", "CLOSE") ?: "CLOSE",
                fireX = p.getFloat("fx", 0.86f),
                fireY = p.getFloat("fy", 0.80f),
                crossX = p.getFloat("cx", 0.5f),
                crossY = p.getFloat("cy", 0.40f),
                radius = p.getFloat("r", 0.20f),
                headLift = p.getFloat("hl", 0.55f),
                bodyLift = p.getFloat("bl", 0.05f),
                gain = p.getFloat("g", 0.92f),
                maxStep = p.getFloat("ms", 0.09f),
                leadMs = p.getInt("lm", 85),
                windowMs = p.getInt("wm", 500),
                repeatMs = p.getInt("rm", 55),
                deadzone = p.getFloat("dz", 0.004f),
                jumpLift = p.getFloat("jl", 0.25f),
                headChance = p.getInt("hc", 85)
            )
        }

        fun save(c: Context, a: AimCfg) {
            c.getSharedPreferences(P, 0).edit()
                .putString("w", a.weapon).putString("d", a.distance)
                .putFloat("fx", a.fireX).putFloat("fy", a.fireY)
                .putFloat("cx", a.crossX).putFloat("cy", a.crossY)
                .putFloat("r", a.radius)
                .putFloat("hl", a.headLift).putFloat("bl", a.bodyLift)
                .putFloat("g", a.gain).putFloat("ms", a.maxStep)
                .putInt("lm", a.leadMs).putInt("wm", a.windowMs)
                .putInt("rm", a.repeatMs).putFloat("dz", a.deadzone)
                .putFloat("jl", a.jumpLift).putInt("hc", a.headChance).apply()
        }
    }
}

object Sh {
    private var proc: java.lang.Process? = null
    private var stdin: BufferedWriter? = null

    fun ready(): Boolean = try {
        Shizuku.pingBinder() && Shizuku.checkSelfPermission() == 0
    } catch (_: Throwable) {
        false
    }

    private fun spawn(cmd: Array<String>): java.lang.Process {
        val m: Method = Shizuku::class.java.getDeclaredMethod(
            "newProcess",
            Array<String>::class.java,
            Array<String>::class.java,
            String::class.java
        )
        m.isAccessible = true
        return m.invoke(null, cmd, null, null) as java.lang.Process
    }

    @Synchronized
    fun open() {
        if (proc != null) return
        val p = spawn(arrayOf("/system/bin/sh"))
        proc = p
        stdin = p.outputStream.bufferedWriter()
        thread(isDaemon = true) {
            runCatching { p.inputStream.bufferedReader().forEachLine { } }
        }
        thread(isDaemon = true) {
            runCatching { p.errorStream.bufferedReader().forEachLine { } }
        }
    }

    @Synchronized
    fun exec(cmd: String) {
        try {
            val w = stdin ?: return
            w.write(cmd)
            w.newLine()
            w.flush()
        } catch (_: Throwable) {
            proc = null
            stdin = null
        }
    }

    fun read(cmd: String): String = runCatching {
        val p = spawn(arrayOf("/system/bin/sh", "-c", cmd))
        val out = p.inputStream.bufferedReader().readText()
        p.waitFor()
        out
    }.getOrDefault("")

    fun stream(vararg cmd: String): java.lang.Process = spawn(arrayOf(*cmd))

    @Synchronized
    fun close() {
        runCatching { stdin?.close() }
        runCatching { proc?.destroy() }
        stdin = null
        proc = null
    }
}

class TapWatch(private val onDown: (Float, Float) -> Unit) {
    @Volatile private var live = false
    private var maxX = 1f
    private var maxY = 1f
    private var w = 1f
    private var h = 1f
    private var lastX = 0f
    private var lastY = 0f
    private var down = false

    private fun touchDevice(): String? {
        var dev: String? = null
        for (line in Sh.read("/system/bin/getevent -p").lines()) {
            if (line.startsWith("add device")) dev = line.substringAfter("/dev/input/").trim()
            if (line.contains("ABS_MT_POSITION_X") && dev != null) return "/dev/input/$dev"
        }
        return null
    }

    private fun readRanges(dev: String) {
        for (line in Sh.read("/system/bin/getevent -p $dev").lines()) {
            val v = Regex("max (\\d+)").find(line)?.groupValues?.get(1)?.toFloat() ?: continue
            if (line.contains("ABS_MT_POSITION_X")) maxX = v.coerceAtLeast(1f)
            if (line.contains("ABS_MT_POSITION_Y")) maxY = v.coerceAtLeast(1f)
        }
    }

    fun start(screenW: Int, screenH: Int) {
        w = screenW.toFloat()
        h = screenH.toFloat()
        val dev = touchDevice() ?: return
        readRanges(dev)
        live = true
        thread(isDaemon = true) {
            runCatching {
                val p: java.lang.Process = Sh.stream("/system/bin/getevent", "-lt", dev)
                p.inputStream.bufferedReader().forEachLine { line ->
                    if (!live) return@forEachLine
                    val parts = line.trim().split(Regex("\\s+"))
                    val code: String = parts.getOrNull(3) ?: return@forEachLine
                    val raw: String = parts.getOrNull(4) ?: return@forEachLine
                    val value: Float = raw.toLongOrNull(16)?.toFloat()
                        ?: when (raw) {
                            "DOWN" -> 1f
                            "UP" -> 0f
                            else -> return@forEachLine
                        }
                    when (code) {
                        "ABS_MT_POSITION_X" -> lastX = value / maxX * w
                        "ABS_MT_POSITION_Y" -> lastY = value / maxY * h
                        "BTN_TOUCH" -> {
                            if (value > 0f) {
                                if (!down) {
                                    down = true
                                    onDown(lastX / w, lastY / h)
                                }
                            } else {
                                down = false
                            }
                        }
                        "ABS_MT_TRACKING_ID" -> {
                            if (raw == "ffffffff" || raw == "-1") {
                                down = false
                            } else if (!down) {
                                down = true
                                onDown(lastX / w, lastY / h)
                            }
                        }
                    }
                }
            }
        }
    }

    fun stop() {
        live = false
    }
}

class AimService : Service() {

    companion object {
        private const val NID = 7311
        private const val CHANNEL = "aim"
        private const val TITLE = "Infinex — الوضع الفائق"
        private const val TEXT = "الوضع الفائق يعمل 💀"
        private const val DEAD = "الالتقاط توقف — اضغط للإعادة"
        @Volatile var running = false
        private var tokenCode = 0
        private var tokenData: Intent? = null
        val hasToken: Boolean get() = tokenData != null

        fun setToken(code: Int, data: Intent) {
            tokenCode = code
            tokenData = data
        }

        fun clearToken() {
            tokenData = null
            tokenCode = 0
        }

        fun start(ctx: Context) {
            val i = Intent(ctx, AimService::class.java)
            if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
        }

        fun stop(ctx: Context) {
            ctx.stopService(Intent(ctx, AimService::class.java))
        }
    }

    private lateinit var cfg: AimCfg
    private var projection: MediaProjection? = null
    private var display: VirtualDisplay? = null
    private var reader: ImageReader? = null
    private var screenW = 1
    private var screenH = 1
    private var capW = 480
    private var capH = 270
    private val tracker = Tracker()
    private var watcher: TapWatch? = null
    private var fireUntil = 0L
    private var lastInject = 0L
    private var busy = false
    private var shot = 0
    private var stopping = false
    private var ht: HandlerThread? = null
    private var hh: Handler? = null

    private val pcb = object : MediaProjection.Callback() {
        override fun onStop() {
            if (stopping) return
            running = false
            clearToken()
            closeCapture()
            notify(DEAD)
        }
    }

    override fun onCreate() {
        super.onCreate()
        cfg = AimCfg.load(this)

        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL, "الوضع الفائق", NotificationManager.IMPORTANCE_LOW)
        )
        startFore(TEXT)

        ht = HandlerThread("aim-frames").also { it.start() }
        hh = Handler(ht!!.looper)

        readMetrics()

        if (Sh.ready()) {
            Sh.open()
            watcher = TapWatch { fx, fy ->
                if (abs(fx - cfg.fireX) < 0.10f && abs(fy - cfg.fireY) < 0.12f) {
                    fireUntil = SystemClock.uptimeMillis() + cfg.windowMs
                }
            }.also { it.start(screenW, screenH) }
        } else {
            notify("الوضع الفائق يعمل 💀 — صلاحية Shizuku ناقصة")
        }

        openCapture()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (tokenData != null && projection == null) {
            readMetrics()
            openCapture()
            notify(TEXT)
        }
        return START_NOT_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        readMetrics()
        mirror()
    }

    override fun onDestroy() {
        running = false
        stopping = true
        watcher?.stop()
        closeCapture()
        Sh.close()
        clearToken()
        hh = null
        ht?.quitSafely()
        ht = null
        super.onDestroy()
    }

    private fun rearm(): PendingIntent {
        val i = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra("aimStart", true)
        return PendingIntent.getActivity(
            this, 77, i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun build(text: String): Notification =
        Notification.Builder(this, CHANNEL)
            .setContentTitle(TITLE)
            .setContentText(text)
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(rearm())
            .build()

    private fun startFore(text: String) {
        val n = build(text)
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(
                NID, n,
                android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
            )
        } else {
            startForeground(NID, n)
        }
    }

    private fun notify(text: String) {
        runCatching {
            getSystemService(NotificationManager::class.java).notify(NID, build(text))
        }
    }

    @Suppress("DEPRECATION")
    private fun realSize(): IntArray {
        val p = Point()
        runCatching {
            (getSystemService(WINDOW_SERVICE) as WindowManager).defaultDisplay.getRealSize(p)
        }
        return intArrayOf(
            if (p.x > 0) p.x else screenW,
            if (p.y > 0) p.y else screenH
        )
    }

    private fun readMetrics() {
        val r = realSize()
        screenW = r[0]
        screenH = r[1]
        val long = maxOf(screenW, screenH)
        val short = minOf(screenW, screenH)
        val k = (long / 480f).coerceAtLeast(1f)
        capW = 480
        capH = (short / k).toInt().coerceIn(240, 1200)
    }

    private fun closeCapture() {
        runCatching { reader?.close() }
        runCatching { display?.release() }
        runCatching { projection?.stop() }
        reader = null
        display = null
        projection = null
    }

    private fun openCapture() {
        closeCapture()
        val data = tokenData ?: return
        val mpm = getSystemService(MediaProjectionManager::class.java)
        projection = try {
            mpm.getMediaProjection(tokenCode, data)
        } catch (_: Throwable) {
            null
        }
        if (projection == null) {
            clearToken()
            notify("تعذر بدء الالتقاط — أعد التشغيل")
            return
        }
        runCatching { projection!!.registerCallback(pcb, Handler(Looper.getMainLooper())) }
        running = true
        mirror()
    }

    private fun mirror() {
        val p = projection ?: return
        runCatching { reader?.close() }
        runCatching { display?.release() }
        reader = ImageReader.newInstance(capW, capH, android.graphics.PixelFormat.RGBA_8888, 2)
        val made = runCatching {
            p.createVirtualDisplay(
                "infinex-aim", capW, capH, resources.displayMetrics.densityDpi,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR, reader!!.surface, null, null
            )
        }.getOrNull()
        if (made == null) {
            hh?.postDelayed({ if (projection != null) mirror() }, 400)
            return
        }
        display = made
        reader!!.setOnImageAvailableListener({ r ->
            runCatching { r.acquireLatestImage()?.let { onFrame(it) } }
        }, hh)
    }

    private fun onFrame(image: Image) {
        try {
            if (!running || busy || !Sh.ready()) return
            busy = true
            val plane = image.planes[0]
            val rowPixels = plane.rowStride / plane.pixelStride
            val buffer = plane.buffer
            buffer.rewind()
            val row = ByteArray(plane.rowStride)
            val pixels = IntArray(rowPixels * image.height)
            var out = 0
            for (y in 0 until image.height) {
                buffer.get(row, 0, plane.rowStride)
                for (x in 0 until rowPixels) {
                    val i = x * plane.pixelStride
                    pixels[out++] = (0xFF shl 24) or
                        ((row[i].toInt() and 0xFF) shl 16) or
                        ((row[i + 1].toInt() and 0xFF) shl 8) or
                        (row[i + 2].toInt() and 0xFF)
                }
            }
            analyse(pixels, rowPixels, image.height)
        } finally {
            image.close()
            busy = false
        }
    }

    private fun analyse(pixels: IntArray, w: Int, h: Int) {
        val now = SystemClock.uptimeMillis()
        val rs = realSize()
        val sw = rs[0].toFloat()
        val sh = rs[1].toFloat()
        val s = min(sw, sh)

        val bars = detect(pixels, w, h, sw / w.toFloat(), sh / h.toFloat())
        val targets = tracker.update(bars, now)
        if (now > fireUntil) return

        val cx = sw * cfg.crossX
        val cy = sh * cfg.crossY
        val target = targets
            .filter { it.bottom > cy - s * 0.12f }
            .minByOrNull { hypot(it.cx - cx, it.bottom - cy) } ?: return
        if (now - lastInject < cfg.repeatMs) return

        // 85% رأس: فوق الشريط. 15% صدر: عند حدّه السفلي.
        shot++
        val head = (shot % 100) < cfg.headChance || shot % 100 == 1
        val aimY = target.bottom - target.w * (if (head) cfg.headLift else cfg.bodyLift)

        var dx = target.cx - cx
        var dy = aimY - cy
        if (hypot(dx, dy) > s * cfg.radius) return

        dy += target.vy * (cfg.leadMs / 1000f)
        if (target.mode == Mode.JUMP) dy -= target.w * cfg.jumpLift

        val dead = s * cfg.deadzone
        if (abs(dx) < dead && abs(dy) < dead) return

        val cap = s * cfg.maxStep
        dx = (dx * cfg.gain).coerceIn(-cap, cap)
        dy = (dy * cfg.gain).coerceIn(-cap, cap)

        val x1 = cx.toInt()
        val y1 = cy.toInt()
        val x2 = (cx + dx).toInt()
        val y2 = (cy + dy).toInt()
        Sh.exec("/system/bin/input swipe $x1 $y1 $x2 $y2 14")
        lastInject = now
    }

    private data class Bar(val cx: Float, val bottom: Float, val w: Float)

    private enum class Mode { STAND, RUN, JUMP }

    private class Track(
        var cx: Float,
        var bottom: Float,
        var w: Float,
        var vx: Float = 0f,
        var vy: Float = 0f,
        var mode: Mode = Mode.STAND,
        var seen: Long = SystemClock.uptimeMillis()
    )

    private fun detect(pixels: IntArray, w: Int, h: Int, kx: Float, ky: Float): List<Bar> {
        val mask = BooleanArray(w * h)
        for (y in 0 until h) {
            val base = y * w
            for (x in 0 until w) {
                val c = pixels[base + x]
                val r = (c shr 16) and 0xFF
                val g = (c shr 8) and 0xFF
                val b = c and 0xFF
                if (r > 135 && r - g > 55 && r - b > 55 && g < 115) mask[base + x] = true
            }
        }

        val out = ArrayList<Bar>(6)
        val stack = ArrayDeque<Int>()

        for (start in mask.indices) {
            if (!mask[start]) continue
            var minX = Int.MAX_VALUE
            var maxX = 0
            var minY = Int.MAX_VALUE
            var maxY = 0
            var count = 0
            stack.clear()
            stack.addLast(start)
            mask[start] = false

            while (stack.isNotEmpty()) {
                val p = stack.removeLast()
                val px = p % w
                val py = p / w
                count++
                if (px < minX) minX = px
                if (px > maxX) maxX = px
                if (py < minY) minY = py
                if (py > maxY) maxY = py
                for (dy in -1..1) {
                    for (dx in -1..1) {
                        val nx = px + dx
                        val ny = py + dy
                        if (nx in 0 until w && ny in 0 until h) {
                            val q = ny * w + nx
                            if (mask[q]) {
                                mask[q] = false
                                stack.addLast(q)
                            }
                        }
                    }
                }
            }

            val bw = maxX - minX + 1
            val bh = maxY - minY + 1
            if (count < 25 || bw < 8) continue
            val aspect = bw.toFloat() / bh
            if (aspect < 1.2f || aspect > 20f) continue
            out.add(Bar((minX + maxX) / 2f * kx, maxY * ky, bw * kx))
        }
        return out
    }

    private inner class Tracker {
        private val list = ArrayList<Track>()

        fun update(bars: List<Bar>, now: Long): List<Track> {
            for (bar in bars) {
                val match = list.minByOrNull { abs(it.cx - bar.cx) + abs(it.bottom - bar.bottom) }
                if (match != null &&
                    abs(match.cx - bar.cx) < 160 &&
                    abs(match.bottom - bar.bottom) < 220
                ) {
                    val dt = ((now - match.seen).coerceAtLeast(16)) / 1000f
                    match.vx = match.vx * 0.6f + ((bar.cx - match.cx) / dt) * 0.4f
                    match.vy = match.vy * 0.6f + ((bar.bottom - match.bottom) / dt) * 0.4f
                    match.mode = when {
                        match.vy < -450f -> Mode.JUMP
                        abs(match.vx) > 420f -> Mode.RUN
                        else -> Mode.STAND
                    }
                    match.cx = bar.cx
                    match.bottom = bar.bottom
                    match.w = bar.w
                    match.seen = now
                } else {
                    list.add(Track(bar.cx, bar.bottom, bar.w, seen = now))
                }
            }
            list.removeAll { now - it.seen > 250 }
            return list
        }
    }
}
