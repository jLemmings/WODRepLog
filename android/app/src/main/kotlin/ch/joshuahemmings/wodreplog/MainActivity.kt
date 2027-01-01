package ch.joshuahemmings.wodreplog

import android.content.ClipData
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.DashPathEffect
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.media.AudioManager
import android.media.MediaMetadataRetriever
import android.media.ToneGenerator
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import androidx.core.content.FileProvider
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.BitmapOverlay
import androidx.media3.effect.OverlayEffect
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Transformer
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale
import kotlin.math.max
import kotlin.math.min

private const val YOUTUBE_PACKAGE = "com.google.android.youtube"

class MainActivity : FlutterActivity() {
    private var toneGenerator: ToneGenerator? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ch.joshuahemmings.wodreplog/beep",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "playBeep" -> {
                    val durationMs = call.argument<Int>("durationMs") ?: 180
                    playBeep(durationMs)
                    result.success(null)
                }
                "stopBeep" -> {
                    stopBeep()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ch.joshuahemmings.wodreplog/app_info",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getVersionName" -> result.success(readVersionName())
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ch.joshuahemmings.wodreplog/video_overlay",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "embedOverlay" -> embedOverlay(call.arguments as? Map<*, *>, result)
                else -> result.notImplemented()
            }
        }

        val framesChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ch.joshuahemmings.wodreplog/video_frames",
        )
        framesChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "decodeFrames" -> decodeFrames(framesChannel, call.arguments as? Map<*, *>, result)
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ch.joshuahemmings.wodreplog/share",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "shareToYouTube" -> {
                    val path = call.argument<String>("path")
                    if (path == null) {
                        result.error("bad_args", "path is required", null)
                    } else {
                        try {
                            result.success(shareToYouTube(path, call.argument<String>("title")))
                        } catch (error: Exception) {
                            result.error("share_failed", error.message, null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun playBeep(durationMs: Int) {
        stopBeep()
        toneGenerator = ToneGenerator(AudioManager.STREAM_MUSIC, 100).also {
            it.startTone(ToneGenerator.TONE_DTMF_9, durationMs)
        }
    }

    private fun stopBeep() {
        toneGenerator?.stopTone()
        toneGenerator?.release()
        toneGenerator = null
    }

    override fun onDestroy() {
        stopBeep()
        super.onDestroy()
    }

    /**
     * Decodes a recording into grayscale frames for the bar path analysis on
     * a background thread. Progress goes back to Dart as `progress` calls.
     */
    private fun decodeFrames(channel: MethodChannel, arguments: Map<*, *>?, result: MethodChannel.Result) {
        val input = arguments?.get("inputPath") as? String
        val output = arguments?.get("outputPath") as? String
        if (input == null || output == null) {
            result.error("bad_args", "inputPath and outputPath are required", null)
            return
        }
        val longSide = (arguments["longSide"] as? Number)?.toInt() ?: 320
        val maxFps = (arguments["maxFps"] as? Number)?.toInt() ?: 60
        val main = Handler(Looper.getMainLooper())
        Thread {
            try {
                val decoded = VideoFrameDecoder(input, output, longSide, maxFps).decode { progress ->
                    main.post { channel.invokeMethod("progress", progress) }
                }
                main.post {
                    result.success(
                        mapOf(
                            "width" to decoded.width,
                            "height" to decoded.height,
                            "timestampsUs" to decoded.timestampsUs,
                        ),
                    )
                }
            } catch (error: Exception) {
                File(output).delete()
                main.post { result.error("decode_failed", error.message ?: error.toString(), null) }
            }
        }.start()
    }

    /**
     * Opens the YouTube app's upload screen with the video. Returns false when
     * YouTube is not installed, so Dart falls back to the share sheet.
     */
    private fun shareToYouTube(path: String, title: String?): Boolean {
        val uri = FileProvider.getUriForFile(this, "$packageName.shared_videos", File(path))
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "video/mp4"
            setPackage(YOUTUBE_PACKAGE)
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = ClipData.newRawUri(null, uri)
            if (!title.isNullOrBlank()) {
                putExtra(Intent.EXTRA_TITLE, title)
                putExtra(Intent.EXTRA_SUBJECT, title)
            }
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        if (intent.resolveActivity(packageManager) == null) return false
        startActivity(intent)
        return true
    }

    private fun readVersionName(): String {
        return packageManager.getPackageInfo(packageName, 0).versionName ?: ""
    }

    @UnstableApi
    private fun embedOverlay(arguments: Map<*, *>?, result: MethodChannel.Result) {
        val inputPath = arguments?.get("inputPath") as? String
        val outputPath = arguments?.get("outputPath") as? String

        if (inputPath.isNullOrBlank() || outputPath.isNullOrBlank()) {
            result.error("invalid_args", "Missing inputPath or outputPath", null)
            return
        }

        val inputFile = File(inputPath)
        if (!inputFile.exists()) {
            result.error("missing_input", "Input video does not exist", inputPath)
            return
        }

        File(outputPath).delete()

        val metadataLines = parseLines(arguments["metadataLines"])
        val timerFrames = (arguments["timerFrames"] as? List<*>)
            ?.map { parseLines(it) }
            ?: emptyList()

        val videoSize = readVideoDisplaySize(inputPath)
        val overlay = ProofOverlay(
            width = videoSize.first,
            height = videoSize.second,
            metadataLines = metadataLines,
            timerFrames = timerFrames,
        )
        val barPath = parseBarPath(arguments, videoSize.first, videoSize.second)
        // The bar path sits under the text panels.
        val overlays = if (barPath.isEmpty()) {
            listOf(overlay)
        } else {
            listOf(BarPathOverlay(videoSize.first, videoSize.second, barPath), overlay)
        }

        val effects = Effects(
            emptyList(),
            listOf<Effect>(OverlayEffect(overlays)),
        )
        val mediaItem = MediaItem.fromUri(Uri.fromFile(inputFile))
        val editedMediaItem = EditedMediaItem.Builder(mediaItem)
            .setEffects(effects)
            .build()

        val transformer = Transformer.Builder(this)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            .addListener(
                object : Transformer.Listener {
                    override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                        result.success(outputPath)
                    }

                    override fun onError(
                        composition: Composition,
                        exportResult: ExportResult,
                        exportException: ExportException,
                    ) {
                        result.error(
                            "overlay_export_failed",
                            exportException.message ?: "Failed to embed overlay",
                            exportException.stackTraceToString(),
                        )
                    }
                },
            )
            .build()

        transformer.start(editedMediaItem, outputPath)
    }

    /**
     * Reads `barPath` (`{t: ms, x, y}` maps in an upright frame whose
     * width / height is `barPathAspect`) and maps the points onto the video:
     * both frames are assumed to show the full height, centred.
     */
    private fun parseBarPath(arguments: Map<*, *>?, width: Int, height: Int): List<BarPoint> {
        val raw = arguments?.get("barPath") as? List<*> ?: return emptyList()
        val videoAspect = width.toFloat() / height
        val sourceAspect = (arguments?.get("barPathAspect") as? Number)?.toFloat() ?: videoAspect
        val factor = sourceAspect / videoAspect
        return raw.mapNotNull { item ->
            val map = item as? Map<*, *> ?: return@mapNotNull null
            val t = (map["t"] as? Number)?.toLong() ?: return@mapNotNull null
            val x = (map["x"] as? Number)?.toFloat() ?: return@mapNotNull null
            val y = (map["y"] as? Number)?.toFloat() ?: return@mapNotNull null
            BarPoint(
                timeMs = t,
                x = (0.5f + (x - 0.5f) * factor) * width,
                y = y * height,
            )
        }.sortedBy { it.timeMs }
    }

    /** Converts a channel list of `{label, value}` maps into pairs. */
    private fun parseLines(raw: Any?): List<Pair<String, String>> {
        return (raw as? List<*>)?.mapNotNull { item ->
            val map = item as? Map<*, *> ?: return@mapNotNull null
            val label = map["label"] as? String ?: ""
            val value = map["value"] as? String ?: ""
            if (value.isBlank()) null else label to value
        } ?: emptyList()
    }

    private fun readVideoDisplaySize(inputPath: String): Pair<Int, Int> {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(inputPath)
            val width = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
                ?.toIntOrNull() ?: 1920
            val height = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
                ?.toIntOrNull() ?: 1080
            val rotation = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)
                ?.toIntOrNull() ?: 0
            if (rotation == 90 || rotation == 270) {
                Pair(height, width)
            } else {
                Pair(width, height)
            }
        } finally {
            retriever.release()
        }
    }
}

/**
 * Draws the proof overlay. All text is computed in Dart: [metadataLines] is
 * static and [timerFrames] holds the timer panel for every second of video.
 */
@UnstableApi
private class ProofOverlay(
    private val width: Int,
    private val height: Int,
    private val metadataLines: List<Pair<String, String>>,
    private val timerFrames: List<List<Pair<String, String>>>,
) : BitmapOverlay() {
    private var cachedSecond = -1
    private var cachedBitmap: Bitmap? = null

    override fun getBitmap(presentationTimeUs: Long): Bitmap {
        val second = max(0, (presentationTimeUs / 1_000_000L).toInt())
        if (cachedBitmap == null || cachedSecond != second) {
            cachedSecond = second
            cachedBitmap = drawOverlay(second)
        }
        return cachedBitmap!!
    }

    private fun timerLinesAt(second: Int): List<Pair<String, String>> {
        if (timerFrames.isEmpty()) return emptyList()
        return timerFrames[min(second, timerFrames.size - 1)]
    }

    private fun drawOverlay(elapsedSeconds: Int): Bitmap {
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val scale = max(0.70f, min(width, height) / 1080f * 0.96f)
        val margin = 24f * scale
        val panelGap = 16f * scale
        val panelWidth = min(width * 0.40f, 520f * scale)
        val timerLines = timerLinesAt(elapsedSeconds)
        if (timerLines.isNotEmpty()) {
            val timerHeight = measurePanelHeight(timerLines, panelWidth, scale)
            drawPanel(
                canvas = canvas,
                left = width - panelWidth - margin,
                top = height - timerHeight - margin,
                width = panelWidth,
                lines = timerLines,
                scale = scale,
            )
        }

        if (metadataLines.isNotEmpty()) {
            val metadataHeight = measurePanelHeight(metadataLines, panelWidth, scale)
            val rightReserve = if (timerLines.isNotEmpty()) panelWidth + panelGap else 0f
            val availableWidth = width - (margin * 2) - rightReserve
            val metadataWidth = min(panelWidth, max(280f * scale, availableWidth))
            drawPanel(
                canvas = canvas,
                left = margin,
                top = height - metadataHeight - margin,
                width = metadataWidth,
                lines = metadataLines,
                scale = scale,
            )
        }

        return bitmap
    }

    private fun measurePanelHeight(
        lines: List<Pair<String, String>>,
        width: Float,
        scale: Float,
    ): Float {
        val padding = 18f * scale
        val labelPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = 12f * scale
            typeface = android.graphics.Typeface.DEFAULT_BOLD
            letterSpacing = 0.08f
        }
        val valuePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = 19f * scale
            typeface = android.graphics.Typeface.DEFAULT_BOLD
        }
        val contentWidth = (width - padding * 2).toInt()
        var contentHeight = padding
        lines.forEach { (label, value) ->
            val labelLayout = staticLayout(label.uppercase(Locale.US), labelPaint, contentWidth)
            val valueLayout = staticLayout(value, valuePaint, contentWidth)
            contentHeight += labelLayout.height + 4f * scale + valueLayout.height + 10f * scale
        }
        return contentHeight + padding - 10f * scale
    }

    private fun drawPanel(
        canvas: Canvas,
        left: Float,
        top: Float,
        width: Float,
        lines: List<Pair<String, String>>,
        scale: Float,
    ) {
        val padding = 18f * scale
        val labelPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(170, 255, 255, 255)
            textSize = 12f * scale
            typeface = android.graphics.Typeface.DEFAULT_BOLD
            letterSpacing = 0.08f
        }
        val valuePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textSize = 19f * scale
            typeface = android.graphics.Typeface.DEFAULT_BOLD
        }
        val contentWidth = (width - padding * 2).toInt()
        var contentHeight = padding
        val layouts = lines.map { (label, value) ->
            val labelLayout = staticLayout(label.uppercase(Locale.US), labelPaint, contentWidth)
            val valueLayout = staticLayout(value, valuePaint, contentWidth)
            contentHeight += labelLayout.height + 4f * scale + valueLayout.height + 10f * scale
            labelLayout to valueLayout
        }
        contentHeight += padding - 10f * scale

        val background = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(150, 0, 0, 0)
        }
        val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(55, 255, 255, 255)
            style = Paint.Style.STROKE
            strokeWidth = 1.5f * scale
        }
        val rect = RectF(left, top, left + width, top + contentHeight)
        canvas.drawRoundRect(rect, 16f * scale, 16f * scale, background)
        canvas.drawRoundRect(rect, 16f * scale, 16f * scale, stroke)

        var y = top + padding
        layouts.forEach { (labelLayout, valueLayout) ->
            canvas.save()
            canvas.translate(left + padding, y)
            labelLayout.draw(canvas)
            canvas.restore()
            y += labelLayout.height + 4f * scale
            canvas.save()
            canvas.translate(left + padding, y)
            valueLayout.draw(canvas)
            canvas.restore()
            y += valueLayout.height + 10f * scale
        }
    }

    private fun staticLayout(text: String, paint: TextPaint, width: Int): StaticLayout {
        return StaticLayout.Builder
            .obtain(text, 0, text.length, paint, width)
            .setAlignment(Layout.Alignment.ALIGN_NORMAL)
            .setLineSpacing(0f, 1.05f)
            .setIncludePad(false)
            .build()
    }
}

/** A tracked bar position, in video pixels. */
private data class BarPoint(val timeMs: Long, val x: Float, val y: Float)

/**
 * Draws the bar path up to the current frame: a dashed vertical line through
 * the starting point (a perfectly straight lift would follow it), the path so
 * far, and the bar's current position.
 *
 * The path only changes when a new point comes into view. It is then drawn
 * into the other of two bitmaps, so Media3 sees a new bitmap and uploads it,
 * without allocating a full frame for every video frame.
 */
@UnstableApi
private class BarPathOverlay(
    private val width: Int,
    private val height: Int,
    private val points: List<BarPoint>,
) : BitmapOverlay() {
    private val buffers = arrayOf(
        Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888),
        Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888),
    )
    private var front = 0
    private var drawnCount = -1

    private val scale = max(0.6f, min(width, height) / 1080f)
    private val accent = Color.rgb(0xE8, 0x47, 0x1C)

    private val outline = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.argb(150, 0, 0, 0)
        style = Paint.Style.STROKE
        strokeWidth = 11f * scale
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }
    private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = accent
        style = Paint.Style.STROKE
        strokeWidth = 6f * scale
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }
    private val reference = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.argb(150, 255, 255, 255)
        style = Paint.Style.STROKE
        strokeWidth = 2.5f * scale
        pathEffect = DashPathEffect(floatArrayOf(14f * scale, 10f * scale), 0f)
    }
    private val dotFill = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
    private val dotRing = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE
        style = Paint.Style.STROKE
        strokeWidth = 3f * scale
    }

    override fun getBitmap(presentationTimeUs: Long): Bitmap {
        val timeMs = presentationTimeUs / 1000L
        var count = 0
        while (count < points.size && points[count].timeMs <= timeMs) count++
        if (count != drawnCount) {
            front = 1 - front
            draw(buffers[front], count)
            drawnCount = count
        }
        return buffers[front]
    }

    private fun draw(bitmap: Bitmap, count: Int) {
        bitmap.eraseColor(Color.TRANSPARENT)
        if (count == 0) return
        val canvas = Canvas(bitmap)
        val start = points[0]
        canvas.drawLine(start.x, 0f, start.x, height.toFloat(), reference)

        // Gaps (the plate was hidden for a moment) are left open.
        val path = Path()
        for (i in 0 until count) {
            val point = points[i]
            if (i == 0 || point.timeMs - points[i - 1].timeMs > 300) {
                path.moveTo(point.x, point.y)
            } else {
                path.lineTo(point.x, point.y)
            }
        }
        canvas.drawPath(path, outline)
        canvas.drawPath(path, line)

        dotFill.color = Color.WHITE
        canvas.drawCircle(start.x, start.y, 7f * scale, dotFill)
        val last = points[count - 1]
        dotFill.color = accent
        canvas.drawCircle(last.x, last.y, 10f * scale, dotFill)
        canvas.drawCircle(last.x, last.y, 10f * scale, dotRing)
    }
}
