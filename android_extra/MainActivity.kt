package com.infinex.hot60pro

import android.app.ActivityManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.IBinder
import android.os.StatFs
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import rikka.shizuku.Shizuku
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.math.cos
import kotlin.math.sin

class MainActivity : FlutterActivity() {
    private val ch = "infinex/core"
    private var pending: MethodChannel.Result? = null
    private var wantAim = false

    private val permListener = Shizuku.OnRequestPermissionResultListener { _, grant ->
        pending?.success(grant == 0)
        pending = null
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        Shizuku.addRequestPermissionResultListener(permListener)

        if (intent?.getBooleanExtra("aimStart", false) == true) {
            intent?.removeExtra("aimStart")
            wantAim = true
            requestCapture()
        }

        MethodChannel(engine.dartExecutor.binaryMessenger, ch).setMethodCallHandler { call, res ->
            when (call.method) {
                "shizukuState" -> res.success(shellReady())
                "requestShizuku" -> {
                    if (!Shizuku.pingBinder()) {
                        res.success(false)
                        return@setMethodCallHandler
                    }
                    if (Shizuku.checkSelfPermission() == 0) {
                        res.success(true)
                        return@setMethodCallHandler
                    }
                    if (Shizuku.shouldShowRequestPermissionRationale()) {
                        res.success(false)
                        return@setMethodCallHandler
                    }
                    pending = res
                    Shizuku.requestPermission(4101)
                }
                "overlayGranted" -> res.success(Settings.canDrawOverlays(this))
                "requestOverlay" -> {
                    startActivity(
                        Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName")
                        )
                    )
                    res.success(true)
                }
                "requestNotif" -> {
                    if (Build.VERSION.SDK_INT >= 33) {
                        requestPermissions(
                            arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 4102
                        )
                    }
                    res.success(true)
                }
                "requestBattery" -> {
                    startActivity(
                        Intent(
                            Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                            Uri.parse("package:$packageName")
                        )
                    )
                    res.success(true)
                }
                "isAdmin" -> res.success(adminActive())
                "requestAdmin" -> {
                    val c = ComponentName(this, AdminReceiver::class.java)
                    startActivity(
                        Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN)
                            .putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, c)
                            .putExtra(DevicePolicyManager.EXTRA_ADD_EXPLANATION, "يمنع الحذف بالخطأ")
                    )
                    res.success(true)
                }
                "startOverlay" -> {
                    startForegroundService(Intent(this, OverlayService::class.java))
                    res.success(true)
                }
                "stopOverlay" -> {
                    stopService(Intent(this, OverlayService::class.java))
                    res.success(true)
                }
                "apply" -> {
                    OverlayService.cfg.dist = call.argument<Int>("dist") ?: 540
                    OverlayService.cfg.dur = call.argument<Int>("dur") ?: 290
                    OverlayService.cfg.angle = call.argument<Int>("angle") ?: 90
                    OverlayService.cfg.repeat = call.argument<Int>("repeat") ?: 1
                    OverlayService.cfg.sweep = call.argument<Boolean>("sweep") ?: true
                    res.success(true)
                }
                "fire" -> {
                    startForegroundService(
                        Intent(this, OverlayService::class.java).setAction("fire")
                    )
                    res.success(true)
                }
                "killBackground" -> {
                    Thread { Shell.run("am kill-all") }.start()
                    res.success(true)
                }
                "freezeBackground" -> {
                    Thread {
                        Shell.run("am kill-all")
                        Shell.run("pm trim-caches 4096M")
                        Shell.run("cmd activity idle-maintenance")
                    }.start()
                    res.success(true)
                }
                "aim.requestCapture" -> {
                    wantAim = true
                    requestCapture()
                    res.success(true)
                }
                "aim.start" -> {
                    val cfg = AimCfg.load(this)
                    call.argument<String>("weapon")?.let { cfg.weapon = it }
                    call.argument<String>("distance")?.let { cfg.distance = it }
                    call.argument<Int>("leadMs")?.let { cfg.leadMs = it }
                    call.argument<Int>("windowMs")?.let { cfg.windowMs = it }
                    call.argument<Double>("gain")?.let { cfg.gain = it.toFloat() }
                    call.argument<Double>("neckK")?.let { cfg.neckK = it.toFloat() }
                    call.argument<Double>("biasK")?.let { cfg.biasK = it.toFloat() }
                    AimCfg.save(this, cfg)
                    wantAim = true
                    if (AimService.hasToken) AimService.start(this) else requestCapture()
                    res.success(true)
                }
                "aim.update" -> {
                    val cfg = AimCfg.load(this)
                    call.argument<Double>("gain")?.let { cfg.gain = it.toFloat() }
                    call.argument<Int>("leadMs")?.let { cfg.leadMs = it }
                    call.argument<Int>("windowMs")?.let { cfg.windowMs = it }
                    AimCfg.save(this, cfg)
                    res.success(true)
                }
                "aim.stop" -> {
                    AimService.stop(this)
                    res.success(true)
                }
                "shizukuInfo" -> bgRun(res) { shizukuInfo() }
                "deviceInfo" -> bgRun(res) { deviceInfo() }
                "installedApps" -> bgRun(res) { launchableApps() }
                "appIcon" -> {
                    val pkg = call.argument<String>("pkg") ?: ""
                    bgRun(res) { appIcon(pkg) }
                }
                "shell" -> {
                    val cmd = call.argument<String>("cmd") ?: ""
                    bgRun(res) { Shell.run(cmd) }
                }
                "launchApp" -> {
                    val pkg = call.argument<String>("pkg") ?: ""
                    val li = packageManager.getLaunchIntentForPackage(pkg)
                    if (li != null) {
                        li.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(li)
                        res.success(true)
                    } else {
                        res.success(false)
                    }
                }
                else -> res.notImplemented()
            }
        }
    }

    private fun requestCapture() {
        val mpm = getSystemService(MediaProjectionManager::class.java)
        startActivityForResult(mpm.createScreenCaptureIntent(), REQ_CAPTURE)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_CAPTURE) return
        if (resultCode == RESULT_OK && data != null) {
            AimService.setToken(resultCode, data)
            AimService.start(this)
        } else {
            Toast.makeText(this, "تم رفض التقاط الشاشة", Toast.LENGTH_SHORT).show()
        }
        wantAim = false
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.getBooleanExtra("aimStart", false)) {
            intent.removeExtra("aimStart")
            wantAim = true
            requestCapture()
        }
    }

    private fun bgRun(res: MethodChannel.Result, f: () -> Any?) {
        Thread {
            var v: Any? = null
            try {
                v = f()
            } catch (_: Throwable) {
            }
            runOnUiThread { try { res.success(v) } catch (_: Throwable) {} }
        }.start()
    }

    private fun shizukuInfo(): Map<String, Any> {
        var running = false
        var granted = false
        var uid = -1
        var ver = -1
        try { running = Shizuku.pingBinder() } catch (_: Throwable) {}
        if (running) {
            try {
                granted = Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
            } catch (_: Throwable) {}
            try { uid = Shizuku.getUid() } catch (_: Throwable) {}
            try { ver = Shizuku.getVersion() } catch (_: Throwable) {}
        }
        val installed = try {
            packageManager.getPackageInfo("moe.shizuku.privileged.api", 0)
            true
        } catch (_: Throwable) {
            false
        }
        return mapOf(
            "running" to running, "granted" to granted, "uid" to uid,
            "version" to ver, "installed" to installed
        )
    }

    private fun cpuTemp(): Double {
        try {
            for (i in 0..40) {
                val t = File("/sys/class/thermal/thermal_zone$i/type")
                if (!t.exists()) continue
                val type = t.readText().trim().lowercase()
                if (type.contains("cpu") || type.contains("soc") || type.contains("tsens") ||
                    type.contains("mtktscpu") || type.contains("big")
                ) {
                    val v = File("/sys/class/thermal/thermal_zone$i/temp").readText().trim().toDouble()
                    return if (v > 1000) v / 1000.0 else v
                }
            }
        } catch (_: Throwable) {}
        return -1.0
    }

    @Suppress("DEPRECATION")
    private fun deviceInfo(): Map<String, Any> {
        val m = HashMap<String, Any>()
        val bi = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        if (bi != null) {
            val lvl = bi.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
            val scale = bi.getIntExtra(BatteryManager.EXTRA_SCALE, 100)
            m["battery"] = if (lvl >= 0 && scale > 0) lvl * 100 / scale else -1
            m["temp"] = bi.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) / 10.0
            m["voltage"] = bi.getIntExtra(BatteryManager.EXTRA_VOLTAGE, 0)
            val st = bi.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
            m["charging"] = st == BatteryManager.BATTERY_STATUS_CHARGING ||
                st == BatteryManager.BATTERY_STATUS_FULL
        }
        try {
            val bm = getSystemService(BATTERY_SERVICE) as BatteryManager
            val cur = Math.abs(bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CURRENT_NOW).toLong())
            m["currentMa"] = (if (cur > 20000L) cur / 1000L else cur).toInt()
        } catch (_: Throwable) {}
        try {
            val am = getSystemService(ACTIVITY_SERVICE) as ActivityManager
            val mi = ActivityManager.MemoryInfo()
            am.getMemoryInfo(mi)
            m["ramTotal"] = mi.totalMem
            m["ramFree"] = mi.availMem
        } catch (_: Throwable) {}
        try {
            val sf = StatFs(Environment.getDataDirectory().path)
            m["storTotal"] = sf.totalBytes
            m["storFree"] = sf.availableBytes
        } catch (_: Throwable) {}
        try {
            val d = windowManager.defaultDisplay
            m["hz"] = d.refreshRate.toDouble()
            m["rates"] = d.supportedModes.map { Math.round(it.refreshRate) }.distinct().sorted()
        } catch (_: Throwable) {}
        m["cpuTemp"] = cpuTemp()
        m["model"] = Build.MODEL ?: ""
        m["android"] = Build.VERSION.RELEASE ?: ""
        m["sdk"] = Build.VERSION.SDK_INT
        m["cores"] = Runtime.getRuntime().availableProcessors()
        return m
    }

    @Suppress("DEPRECATION")
    private fun launchableApps(): List<Map<String, String>> {
        val i = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val list = packageManager.queryIntentActivities(i, 0)
        val out = ArrayList<Map<String, String>>()
        val seen = HashSet<String>()
        for (r in list) {
            val pkg = r.activityInfo.packageName
            if (pkg == packageName || !seen.add(pkg)) continue
            out.add(mapOf("pkg" to pkg, "name" to r.loadLabel(packageManager).toString()))
        }
        return out
    }

    private fun appIcon(pkg: String): ByteArray? {
        return try {
            val d = packageManager.getApplicationIcon(pkg)
            val size = 128
            val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val c = android.graphics.Canvas(bmp)
            d.setBounds(0, 0, size, size)
            d.draw(c)
            val bo = ByteArrayOutputStream()
            bmp.compress(Bitmap.CompressFormat.PNG, 100, bo)
            bo.toByteArray()
        } catch (_: Throwable) {
            null
        }
    }

    private fun shellReady(): Boolean = try {
        Shizuku.pingBinder() && Shizuku.checkSelfPermission() == 0
    } catch (e: Throwable) {
        false
    }

    private fun adminActive(): Boolean {
        val dpm = getSystemService(DEVICE_POLICY_SERVICE) as DevicePolicyManager
        return dpm.isAdminActive(ComponentName(this, AdminReceiver::class.java))
    }

    override fun onDestroy() {
        Shizuku.removeRequestPermissionResultListener(permListener)
        super.onDestroy()
    }

    private companion object {
        const val REQ_CAPTURE = 9001
    }
}

class Cfg {
    var dist = 540
    var dur = 290
    var angle = 90
    var repeat = 1
    var sweep = true
}

class OverlayService : Service() {
    companion object {
        val cfg = Cfg()
    }

    private lateinit var wm: WindowManager
    private var cross: View? = null
    private var handle: View? = null
    private var panel: View? = null
    private var aim: AimCfg = AimCfg()
    private var rf = 0.86f
    private var ry = 0.80f
    private var crx = 0.5f
    private var cry = 0.40f

    override fun onBind(i: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        wm = getSystemService(WINDOW_SERVICE) as WindowManager
        aim = AimCfg.load(this)
        rf = aim.fireX
        ry = aim.fireY
        crx = aim.crossX
        cry = aim.crossY
        startForeground(9, notif())
        addCross()
        addHandle()
    }

    override fun onStartCommand(i: Intent?, f: Int, s: Int): Int {
        if (i?.action == "fire") fire()
        return START_STICKY
    }

    override fun onDestroy() {
        listOf(cross, handle, panel).forEach {
            try { if (it != null) wm.removeView(it) } catch (_: Throwable) {}
        }
        super.onDestroy()
    }

    private fun notif(): Notification {
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        nm.createNotificationChannel(
            NotificationChannel("h", "infinex", NotificationManager.IMPORTANCE_LOW)
        )
        return Notification.Builder(this, "h")
            .setContentTitle("infinex HOT 60 Pro")
            .setContentText("اسحب التقاطع لمستوى الرقبة ثم شغّل التصويب")
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setOngoing(true)
            .build()
    }

    private fun lp(touch: Boolean) = WindowManager.LayoutParams(
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            (if (touch) 0 else WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE) or
            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
        PixelFormat.TRANSLUCENT
    )

    private fun bg(c: Int, r: Float) = GradientDrawable().apply {
        setColor(c)
        cornerRadius = r
        setStroke(2, Color.argb(120, 0, 210, 255))
    }

    private fun px(v: Float, total: Int) = (v * total).toInt()

    private fun addCross() {
        val v = CrosshairView(this)
        val p = lp(true)
        p.width = 130
        p.height = 130
        p.gravity = Gravity.TOP or Gravity.START
        var ox = 0
        var oy = 0
        p.x = px(crx, resources.displayMetrics.widthPixels) - 65
        p.y = px(cry, resources.displayMetrics.heightPixels) - 65
        v.setOnTouchListener { _, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> {
                    ox = p.x - e.rawX.toInt()
                    oy = p.y - e.rawY.toInt()
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    p.x = e.rawX.toInt() + ox
                    p.y = e.rawY.toInt() + oy
                    wm.updateViewLayout(v, p)
                    true
                }
                MotionEvent.ACTION_UP -> {
                    val dm = resources.displayMetrics
                    crx = p.x.toFloat() / dm.widthPixels
                    cry = p.y.toFloat() / dm.heightPixels
                    aim.crossX = crx
                    aim.crossY = cry
                    AimCfg.save(this, aim)
                    true
                }
                else -> false
            }
        }
        wm.addView(v, p)
        cross = v
    }

    private fun addHandle() {
        val tv = TextView(this)
        tv.text = "≡"
        tv.setTextColor(Color.WHITE)
        tv.textSize = 20f
        tv.gravity = Gravity.CENTER
        tv.background = bg(Color.argb(200, 8, 20, 40), 200f)
        val p = lp(true)
        p.width = 130
        p.height = 130
        p.gravity = Gravity.TOP or Gravity.START
        p.x = 30
        p.y = 300
        var ox = 0
        var oy = 0
        tv.setOnTouchListener { _, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> {
                    ox = p.x - e.rawX.toInt()
                    oy = p.y - e.rawY.toInt()
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    p.x = e.rawX.toInt() + ox
                    p.y = e.rawY.toInt() + oy
                    wm.updateViewLayout(tv, p)
                    true
                }
                MotionEvent.ACTION_UP -> {
                    toggle()
                    true
                }
                else -> false
            }
        }
        wm.addView(tv, p)
        handle = tv
    }

    private fun toggle() {
        if (panel != null) {
            try { wm.removeView(panel) } catch (_: Throwable) {}
            panel = null
            return
        }
        val root = LinearLayout(this)
        root.orientation = LinearLayout.VERTICAL
        root.setPadding(20, 20, 20, 20)
        root.background = bg(Color.argb(228, 4, 10, 22), 26f)
        root.addView(btn("🎯 طلقة رأس") { fire() })
        root.addView(btn("×3 رشقة") { fire(3) })
        root.addView(btn("⚡ تشغيل التصويب") { startAim() })
        root.addView(btn("■ إيقاف التصويب") { stopAim() })
        root.addView(btn("📍 تهيئة زر الإطلاق") { calib() })
        root.addView(btn("✖ إغلاق") { stopSelf() })
        val p = lp(true)
        p.gravity = Gravity.TOP or Gravity.START
        p.x = 30
        p.y = 460
        wm.addView(root, p)
        panel = root
    }

    private fun btn(t: String, f: () -> Unit): TextView {
        val v = TextView(this)
        v.text = t
        v.textSize = 12f
        v.setTextColor(Color.WHITE)
        v.gravity = Gravity.CENTER
        v.setPadding(14, 16, 14, 16)
        v.background = bg(Color.argb(150, 12, 28, 52), 16f)
        v.setOnClickListener { f() }
        val lp = LinearLayout.LayoutParams(-1, -2)
        lp.topMargin = 8
        v.layoutParams = lp
        return v
    }

    private fun startAim() {
        if (!Shell.ready()) {
            Toast.makeText(this, "صلاحية Shizuku ناقصة", Toast.LENGTH_SHORT).show()
            return
        }
        val i = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra("aimStart", true)
        startActivity(i)
        Toast.makeText(this, "وافق على التقاط الشاشة", Toast.LENGTH_LONG).show()
    }

    private fun stopAim() {
        AimService.stop(this)
        Toast.makeText(this, "تم إيقاف التصويب", Toast.LENGTH_SHORT).show()
    }

    private fun calib() {
        if (panel != null) {
            try { wm.removeView(panel) } catch (_: Throwable) {}
            panel = null
        }
        Toast.makeText(this, "دوس على زر الإطلاق", Toast.LENGTH_SHORT).show()
        val cover = View(this)
        cover.setBackgroundColor(Color.argb(70, 0, 0, 0))
        val p = lp(true)
        p.width = -1
        p.height = -1
        p.gravity = Gravity.TOP or Gravity.START
        cover.setOnTouchListener { _, e ->
            if (e.action == MotionEvent.ACTION_UP) {
                val dm = resources.displayMetrics
                rf = e.rawX / dm.widthPixels
                ry = e.rawY / dm.heightPixels
                aim.fireX = rf
                aim.fireY = ry
                AimCfg.save(this, aim)
                Toast.makeText(this, "تم", Toast.LENGTH_SHORT).show()
                try { wm.removeView(cover) } catch (_: Throwable) {}
            }
            true
        }
        wm.addView(cover, p)
    }

    private fun fire(times: Int = cfg.repeat) {
        if (!Shell.ready()) {
            Toast.makeText(this, "صلاحية Shizuku ناقصة", Toast.LENGTH_SHORT).show()
            return
        }
        val dm = resources.displayMetrics
        val fx = px(rf, dm.widthPixels)
        val fy = px(ry, dm.heightPixels)
        val a = Math.toRadians(cfg.angle.toDouble())
        val base = (cfg.dist.toFloat() / 1000f * dm.widthPixels).toInt()
        val mults = if (cfg.sweep) listOf(0.70f, 1.0f, 1.45f) else listOf(1.0f)
        Thread {
            repeat(times) {
                for (m in mults) {
                    val d = (base * m).toInt()
                    val ex = (fx + d * cos(a)).toInt()
                    val ey = (fy - d * sin(a)).toInt()
                    Shell.run("input swipe $fx $fy $ex $ey ${cfg.dur}")
                    Thread.sleep(80)
                }
            }
        }.start()
    }
}