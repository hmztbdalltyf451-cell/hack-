package com.infinex.hot60pro

import android.app.admin.DeviceAdminReceiver
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.view.View
import rikka.shizuku.Shizuku

object Shell {
    fun ready(): Boolean = try {
        Shizuku.pingBinder() && Shizuku.checkSelfPermission() == 0
    } catch (e: Throwable) { false }

    fun run(cmd: String): String {
        if (!ready()) return "shizuku_not_ready"
        return try {
            val m = Shizuku::class.java.getDeclaredMethod(
                "newProcess",
                Array<String>::class.java,
                Array<String>::class.java,
                String::class.java
            )
            m.isAccessible = true
            val p = m.invoke(null, arrayOf("sh", "-c", "($cmd) 2>&1"), null, null) as Process
            val out = p.inputStream.bufferedReader().readText()
            p.waitFor()
            out.ifBlank { "ok" }
        } catch (e: Throwable) { "err" }
    }
}

class AdminReceiver : DeviceAdminReceiver()

class CrosshairView(c: Context) : View(c) {
    private val ring = Paint().apply {
        style = Paint.Style.STROKE; strokeWidth = 3f
        color = Color.argb(210, 0, 255, 140); isAntiAlias = true
    }
    private val dot = Paint().apply {
        style = Paint.Style.FILL; color = Color.argb(240, 255, 40, 40); isAntiAlias = true
    }
    private val tick = Paint().apply {
        style = Paint.Style.STROKE; strokeWidth = 2f
        color = Color.argb(170, 0, 255, 140); isAntiAlias = true
    }

    override fun onDraw(canvas: Canvas) {
        val cx = width / 2f; val cy = height / 2f; val r = width / 2f - 6f
        canvas.drawCircle(cx, cy, r, ring)
        canvas.drawCircle(cx, cy, 3.5f, dot)
        canvas.drawLine(cx - r, cy, cx - r + 8f, cy, tick)
        canvas.drawLine(cx + r, cy, cx + r - 8f, cy, tick)
        canvas.drawLine(cx, cy - r, cx, cy - r + 8f, tick)
        canvas.drawLine(cx, cy + r, cx, cy + r - 8f, tick)
    }
}
