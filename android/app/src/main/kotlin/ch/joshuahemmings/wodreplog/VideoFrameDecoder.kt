package ch.joshuahemmings.wodreplog

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileOutputStream
import kotlin.math.max

/**
 * Decodes a video into small upright grayscale frames for the bar path
 * analysis (lib/application/decoded_frames.dart reads them).
 *
 * Every frame is block-averaged down so its long side is about [longSide]
 * pixels, turned upright by the video's rotation, and appended to
 * [outputPath] as width × height bytes.
 */
class VideoFrameDecoder(
    private val inputPath: String,
    private val outputPath: String,
    private val longSide: Int,
    private val maxFps: Int,
) {
    class Result(val width: Int, val height: Int, val timestampsUs: LongArray)

    fun decode(onProgress: (Double) -> Unit): Result {
        val rotation = readRotation()
        val extractor = MediaExtractor()
        extractor.setDataSource(inputPath)
        val track = (0 until extractor.trackCount).firstOrNull { index ->
            extractor.getTrackFormat(index).getString(MediaFormat.KEY_MIME)
                ?.startsWith("video/") == true
        } ?: throw IllegalArgumentException("No video track in $inputPath")
        extractor.selectTrack(track)
        val format = extractor.getTrackFormat(track)
        val mime = format.getString(MediaFormat.KEY_MIME)!!
        val durationUs =
            if (format.containsKey(MediaFormat.KEY_DURATION)) format.getLong(MediaFormat.KEY_DURATION) else 0L
        format.setInteger(
            MediaFormat.KEY_COLOR_FORMAT,
            MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible,
        )

        val codec = MediaCodec.createDecoderByType(mime)
        val timestamps = ArrayList<Long>()
        var outWidth = 0
        var outHeight = 0
        val minGapUs = 1_000_000L / maxFps - 2_000L
        var lastKeptUs = Long.MIN_VALUE
        var lastProgressUs = 0L

        try {
            codec.configure(format, null, null, 0)
            codec.start()
            BufferedOutputStream(FileOutputStream(File(outputPath)), 1 shl 16).use { out ->
                val info = MediaCodec.BufferInfo()
                var inputDone = false
                var outputDone = false
                while (!outputDone) {
                    if (!inputDone) {
                        val inIndex = codec.dequeueInputBuffer(10_000)
                        if (inIndex >= 0) {
                            val buffer = codec.getInputBuffer(inIndex)!!
                            val size = extractor.readSampleData(buffer, 0)
                            if (size < 0) {
                                codec.queueInputBuffer(
                                    inIndex, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                                )
                                inputDone = true
                            } else {
                                codec.queueInputBuffer(inIndex, 0, size, extractor.sampleTime, 0)
                                extractor.advance()
                            }
                        }
                    }
                    val outIndex = codec.dequeueOutputBuffer(info, 10_000)
                    if (outIndex < 0) continue
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) outputDone = true
                    val timeUs = info.presentationTimeUs
                    if (info.size > 0 && timeUs - lastKeptUs >= minGapUs) {
                        val image = codec.getOutputImage(outIndex)
                        if (image != null) {
                            val frame = downsample(image, rotation)
                            image.close()
                            if (outWidth == 0) {
                                outWidth = frame.width
                                outHeight = frame.height
                            }
                            // Resolution changes mid-video are not expected;
                            // skip such frames rather than corrupt the file.
                            if (frame.width == outWidth && frame.height == outHeight) {
                                out.write(frame.pixels)
                                timestamps.add(timeUs)
                                lastKeptUs = timeUs
                            }
                        }
                    }
                    codec.releaseOutputBuffer(outIndex, false)
                    if (durationUs > 0 && timeUs - lastProgressUs > 250_000) {
                        lastProgressUs = timeUs
                        onProgress((timeUs.toDouble() / durationUs).coerceIn(0.0, 1.0))
                    }
                }
            }
        } finally {
            try {
                codec.stop()
            } catch (_: IllegalStateException) {
                // Never started.
            }
            codec.release()
            extractor.release()
        }
        onProgress(1.0)
        return Result(outWidth, outHeight, timestamps.toLongArray())
    }

    private fun readRotation(): Int {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(inputPath)
            val degrees = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)
                ?.toIntOrNull() ?: 0
            ((degrees % 360) + 360) % 360
        } finally {
            retriever.release()
        }
    }

    private class Frame(val width: Int, val height: Int, val pixels: ByteArray)

    /**
     * Averages step × step blocks of the luma plane, then rotates the result
     * clockwise by [rotation] degrees so it is upright.
     */
    private fun downsample(image: android.media.Image, rotation: Int): Frame {
        val crop = image.cropRect
        val plane = image.planes[0]
        val buffer = plane.buffer
        val rowStride = plane.rowStride
        val pixelStride = plane.pixelStride
        val srcWidth = crop.width()
        val srcHeight = crop.height()
        val step = max(1, max(srcWidth, srcHeight) / longSide)
        val sw = srcWidth / step
        val sh = srcHeight / step
        val sums = IntArray(sw)
        val row = ByteArray(rowStride)
        val small = ByteArray(sw * sh)
        val blockArea = step * step

        for (sy in 0 until sh) {
            sums.fill(0)
            for (dy in 0 until step) {
                val y = crop.top + sy * step + dy
                val start = y * rowStride
                val length = minOf(rowStride, buffer.limit() - start)
                if (length <= 0) continue
                buffer.position(start)
                buffer.get(row, 0, length)
                var x = crop.left * pixelStride
                for (sx in 0 until sw) {
                    var sum = 0
                    for (dx in 0 until step) {
                        if (x < length) sum += row[x].toInt() and 0xFF
                        x += pixelStride
                    }
                    sums[sx] += sum
                }
            }
            for (sx in 0 until sw) {
                small[sy * sw + sx] = (sums[sx] / blockArea).toByte()
            }
        }

        val quarter = rotation == 90 || rotation == 270
        val ow = if (quarter) sh else sw
        val oh = if (quarter) sw else sh
        if (rotation == 0) return Frame(sw, sh, small)
        val out = ByteArray(ow * oh)
        for (sy in 0 until sh) {
            for (sx in 0 until sw) {
                val target = when (rotation) {
                    90 -> sx * ow + (sh - 1 - sy)
                    180 -> (sh - 1 - sy) * ow + (sw - 1 - sx)
                    else -> (sw - 1 - sx) * ow + sy // 270
                }
                out[target] = small[sy * sw + sx]
            }
        }
        return Frame(ow, oh, out)
    }
}
