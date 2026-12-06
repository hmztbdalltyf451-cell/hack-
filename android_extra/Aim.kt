package com.infinex.hot60pro

import android.app.*
import android.content.*
import android.content.res.Configuration
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.*
import android.view.InputDevice
import android.view.InputEvent
import android.view.MotionEvent
import rikka.shizuku.Shizuku
import java.lang.reflect.Method
import kotlin.concurrent.thread
import kotlin.math.abs
import kotlin.math.hypot

/**
 * إعدادات محرك التصويب. كل القيم النسبية بكسر من أبعاد الشاشة.
 */
data class AimCfg(
    var weapon: String = "SHOTGUN",
    var distance: String = "CLOSE",
    var fireX: Float = 0.86f,
    var fireY: Float = 0.80f,
    var crossX: Float = 0.5f,
    var crossY: Float = 0.40f,
    var radius: Float = 0.13f,
    var neckK: Float = 0.55f,
    var biasK: Float = 0.12f,
    var gain: Float = 0.85f,
    var maxStep: Float = 0.09f,
    var leadMs: Int = 70,
    var windowMs: Int = 380,
    var repeatMs: Int = 40,
    var deadzone: Float = 0.006f,
    var jumpLift: Float = 0.25f
) {
    companion object {
        private const val P = "aim_cfg"

        fun load(c: Context): AimCfg {
            val p = c.getSharedPreferences(P, 0)
            return AimCfg(
                weapon = p.getString("w", "SHOTGUN") ?: "SHOTGUN",
                distance = p.getString("d", "CLOSE") ?: "CLOSE",
                fireX = p.getFloat("fx", 0.86f),
                fireY = p.getFloat("fy", 0.80f),
                crossX = p.getFloat("cx", 0.5f),
                crossY = p.getFloat("cy", 0.40f),
                radius = p.getFloat("r", 0.13f),
                neckK = p.getFloat("nk", 0.55f),
                biasK = p.getFloat("bk", 0.12f),
                gain = p.getFloat("g", 0.85f),
                maxStep = p.getFloat("ms", 0.09f),
                leadMs = p.getInt("lm", 70),
                windowMs = p.getInt("wm", 380),
                repeatMs = p.getInt("rm", 40),
                deadzone = p.getFloat("dz", 0.006f),
                jumpLift = p.getFloat("jl", 0.25f)
            )
        }

        fun save(c: Context, a: AimCfg) {
            c.getSharedPreferences(P, 0).edit()
                .putString("w", a.weapon).putString("d", a.distance)
                .putFloat("fx", a.fireX).putFloat("fy", a.fireY)
                .putFloat("cx", a.crossX).putFloat("cy", a.crossY)
                .putFloat("r", a.radius)
                .putFloat("nk", a.neckK).putFloat("bk", a.biasK)
                .putFloat("g", a.gain).putFloat("ms", a.maxStep)
                .putInt("lm", a.leadMs).putInt("wm", a.windowMs)
                .putInt("rm", a.repeatMs).putFloat("dz", a.deadzone)
                .putFloat("jl", a.jumpLift).apply()
        }
    }
}

/**
 * خدمة مستخدم داخل Shizuku (UID 2000). تحقن أحداث لمس عبر InputManager
 * بدون فتح عملية shell لكل سحبة.
 */
class InjectorService : Shizuku.UserService() {
    private lateinit var inject: Method
    private lateinit var input: Any
    private var seq = 0

    override fun onCreate() {
        val cls = Class.forName("android.hardware.input.InputManager")
        input = cls.getMethod("getInstance").invoke(null)!!
        inject = cls.getMethod(
            "injectInputEvent",
            InputEvent::class.java,
            Int::class.javaPrimitiveType
        )
    }

    override fun onDestroy() {}

    private fun send(e: MotionEvent) {
        inject.invoke(input, e, InputManager.INJECT_INPUT_EVENT_MODE_ASYNC)
    }

    private fun build(
        down: Long,
        t: Long,
        action: Int,
        actionIndex: Int,
        vararg pts: FloatArray
    ): MotionEvent {
        val props = pts.map {
            MotionEvent.PointerProperties().apply {
                id = it[2].toInt()
                toolType = MotionEvent.TOOL_TYPE_FINGER
            }
        }.toTypedArray()
        val coords = pts.map {
            MotionEvent.PointerCoords().apply {
                x = it[0]; y = it[1]; pressure = 1f; size = 1f
            }
        }.toTypedArray()
        return MotionEvent.obtain(
            down, t, action, pts.size, props, coords,
            0, 0, 1f, 1f, 0, 0, InputDevice.SOURCE_TOUCHSCREEN, 0
        )
    }

    /** سحبة قصيرة تُحقن كإصبع ثانٍ فوق الإصبع المرفوع على زر الإطلاق. */
    fun swipe(x1: Float, y1: Float, x2: Float, y2: Float, ms: Long) {
        seq = (seq + 1) % 40
        val id = 8 + seq
        val down = SystemClock.uptimeMillis()
        val anchor = floatArrayOf(x1, y1, 0f)
        val me = floatArrayOf(x1, y1, id.toFloat())

        send(build(down, down, MotionEvent.ACTION_POINTER_DOWN, 1, anchor, me))

        val steps = 2
        for (i in 1..steps) {
            val f = i.toFloat() / steps
            SystemClock.sleep((ms / steps).coerceAtLeast(1))
            send(
                build(
                    down, down + (ms * f).toLong(), MotionEvent.ACTION_MOVE, 1,
                    anchor, floatArrayOf(x1 + (x2 - x1) * f, y1 + (y2 - y1) * f, id.toFloat())
                )
            )
        }
        send(build(down, down + ms, MotionEvent.ACTION_POINTER_UP, 1,
            anchor, floatArrayOf(x2, y2, id.toFloat())))
    }

    fun ping(): String = "ok"
}

object Injector {
    @Volatile private var svc: InjectorService? = null
    @Volatile private var bound = false

    private val args: Shizuku.UserServiceArgs by lazy {
        Shizuku.UserServiceArgs(
            ComponentName(BuildConfig.APPLICATION_ID, InjectorService::class.java.name)
        ).daemon(false).debuggable(BuildConfig.DEBUG).processNameSuffix("inj").version(1)
    }

    private val conn = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            svc = Shizuku.UserService(binder)
            bound = true
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            svc = null
            bound = false
        }
    }

    val ready: Boolean get() = svc != null

    fun bind() {
        if (bound) return
        runCatching { Shizuku.bindUserService(args, conn) }
    }

    fun unbind() {
        runCatching { Shizuku.unbindUserService(args, conn, true) }
        svc = null
        bound = false
    }

    fun swipe(x1: Float, y1: Float, x2: Float, y2: Float, ms: Long = 14) {
        svc?.swipe(x1, y1, x2, y2, ms)
    }
}

/**
 * يرصد ضغطة الإطلاق من طبقة اللمس الخام (getevent عبر Shizuku).
 * يعطي إحداثيات نسبية جاهزة للمقارنة بموضع الزر.
 */
class TapWatch(private val onDown: (Float, Float) -> Unit) {
    @Volatile private var live = false
    private var maxX = 1f
    private var maxY = 1f
    private var w = 1f
    private var h = 1f
    private var lastX = 0f
    private var lastY = 0f

    private fun shell(cmd: String): String = runCatching {
        val m = Shizuku::class.java.getDeclaredMethod(
            "newProcess",
            Array<String>::class.java,
            Array<String>::class.java,
            String::class.java
        )
        m.isAccessible = true
        val p = m.invoke(null, arrayOf("sh", "-c", cmd), null, null) as Process
        val out = p.inputStream.bufferedReader().readText()
        p.waitFor()
        out
    }.getOrDefault("")

    private fun process(vararg cmd: String): Process {
        val m = Shizuku::class.java.getDeclaredMethod(
            "newProcess",
            Array<String>::class.java,
            Array<String>::class.java,
            String::class.java
        )
        m.isAccessible = true
        return m.invoke(null, arrayOf(*cmd), null, null) as Process
    }

    private fun touchDevice(): String? {
        var dev: String? = null
        for (line in shell("getevent -p").lines()) {
            if (line.startsWith("add device")) dev = line.substringAfter("/dev/input/").trim()
            if (line.contains("ABS_MT_POSITION_X") && dev != null) return "/dev/input/$dev"
        }
        return null
    }

    private fun readRanges(dev: String) {
        for (line in shell("getevent -p $dev").lines()) {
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
                process("getevent", "-lt", dev).inputStream.bufferedReader().forEachLine { line ->
                    if (!live) return@forEachLine
                    val parts = line.trim().split(Regex("\\s+"))
                    val code = parts.getOrNull(3) ?: return@forEachLine
                    val value = parts.getOrNull(4)?.toLongOrNull(16)?.toFloat() ?: return@forEachLine
                    when {
                        code == "ABS_MT_POSITION_X" -> lastX = value / maxX * w
                        code == "ABS_MT_POSITION_Y" -> lastY = value / maxY * h
                        code == "BTN_TOUCH" && value > 0f -> onDown(lastX / w, lastY / h)
                    }
                }
            }
        }
    }

    fun stop() {
        live = false
    }
}

/**
 * خدمة التحليل البصري. تعمل في الخلفية بلا أي نافذة عائمة.
 */
class AimService : Service() {

    companion object {
        private const val NID = 7311
        @Volatile var running = false
        private var tokenCode = 0
        private var tokenData: Intent? = null
        val hasToken: Boolean get() = tokenData != null

        fun setToken(code: Int, data: Intent) {
            tokenCode = code
            tokenData = data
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

    override fun onCreate() {
        super.onCreate()
        cfg = AimCfg.load(this)
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL, "Aim", NotificationManager.IMPORTANCE_LOW)
        )
        val n = Notification.Builder(this, CHANNEL)
            .setContentTitle("Infinex — التصويب نشط")
            .setContentText("التحليل البصري يعمل في الخلفية")
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setOngoing(true)
            .build()

        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(
                NID, n,
                android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
            )
        } else {
            startForeground(NID, n)
        }

        readMetrics()
        Injector.bind()
        watcher = TapWatch { fx, fy ->
            val nearX = abs(fx - cfg.fireX) < 0.10f
            val nearY = abs(fy - cfg.fireY) < 0.12f
            if (nearX && nearY) fireUntil = SystemClock.uptimeMillis() + cfg.windowMs
        }.also { it.start(screenW, screenH) }

        openCapture()
        running = true
    }

    override fun onDestroy() {
        running = false
        watcher?.stop()
        reader?.close()
        display?.release()
        projection?.stop()
        Injector.unbind()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        readMetrics()
        openCapture()
    }

    private fun readMetrics() {
        val dm = resources.displayMetrics
        screenW = dm.widthPixels
        screenH = dm.heightPixels
        val k = (screenW / 480f).coerceAtLeast(1f)
        capW = 480
        capH = (screenH / k).toInt().coerceAtLeast(1)
    }

    private fun openCapture() {
        reader?.close()
        display?.release()
        projection?.stop()

        val data = tokenData ?: return
        val mpm = getSystemService(MediaProjectionManager::class.java)
        projection = mpm.getMediaProjection(tokenCode, data) ?: return

        reader = ImageReader.newInstance(capW, capH, android.graphics.PixelFormat.RGBA_8888, 2)
        display = projection!!.createVirtualDisplay(
            "infinex-aim", capW, capH, resources.displayMetrics.densityDpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR, reader!!.surface, null, null
        )
        reader!!.setOnImageAvailableListener({ r ->
            runCatching { onFrame(r.acquireLatestImage()!!) }
        }, Handler(Looper.getMainLooper()))
    }

    private fun onFrame(image: Image) {
        try {
            if (!running || busy || !Injector.ready) return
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
        val bars = detect(pixels, w, h, screenW / w.toFloat(), screenH / h.toFloat())
        val targets = tracker.update(bars, now)
        if (now > fireUntil) return

        val cx = screenW * cfg.crossX
        val cy = screenH * cfg.crossY
        val target = targets
            .filter { it.bottom > cy - screenW * 0.10f }
            .minByOrNull { hypot(it.cx - cx, it.bottom - cy) } ?: return
        if (now - lastInject < cfg.repeatMs) return

        var dx = target.cx - cx
        var dy = (target.bottom + target.w * (cfg.neckK + cfg.biasK)) - cy
        if (hypot(dx, dy) > screenW * cfg.radius) return

        dy += target.vy * (cfg.leadMs / 1000f)
        if (target.mode == Mode.JUMP) dy -= target.w * cfg.jumpLift

        val dead = screenW * cfg.deadzone
        if (abs(dx) < dead && abs(dy) < dead) return

        val cap = screenW * cfg.maxStep
        dx = (dx * cfg.gain).coerceIn(-cap, cap)
        dy = (dy * cfg.gain).coerceIn(-cap, cap)

        Injector.swipe(cx, cy, cx + dx, cy + dy, 14)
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

    /** يكشف أشرطة الصحة الحمراء فوق رؤوس الخصوم. */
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
            if (aspect < 2f || aspect > 16f) continue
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

    private companion object {
        const val CHANNEL = "aim"
    }
}