package cn.yooss.moodiary_native

import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.media.MediaMetadataRetriever
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.CancellationSignal
import android.os.Environment
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.util.Size
import android.webkit.MimeTypeMap
import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import kotlin.coroutines.resume
import kotlin.coroutines.suspendCoroutine
import kotlin.math.roundToInt

internal fun photoSize(width: Int, height: Int, size: Int): Pair<Int, Int> {
    val scale = minOf(1.0, size.toDouble() / maxOf(width, height))
    return (width * scale).roundToInt().coerceAtLeast(1) to (height * scale).roundToInt().coerceAtLeast(1)
}

internal class PhotoTransfers(private val context: Context, private val query: PhotoQuery) {
    private val resolver = context.contentResolver

    fun thumbnail(id: String, size: Int, exact: Boolean, signal: CancellationSignal): LibraryPixels {
        val uri = photoUri(id)
        val video = id.startsWith("v:")
        val source = when {
            Build.VERSION.SDK_INT >= 29 && (!exact || video) ->
                resolver.loadThumbnail(uri, Size(size, size), signal)
            video -> videoFrame(uri, size)
            else -> ImageDecoder.decodeBitmap(ImageDecoder.createSource(resolver, uri)) { decoder, info, _ ->
                signal.throwIfCanceled()
                val (w, h) = photoSize(info.size.width, info.size.height, size)
                decoder.setTargetSize(w, h)
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            }
        }
        try {
            signal.throwIfCanceled()
            val (w, h) = photoSize(source.width, source.height, size)
            val scaled = Bitmap.createScaledBitmap(source, w, h, true)
            // Android's native ARGB_8888 storage is premultiplied RGBA in byte order.
            val bitmap = if (scaled.config == Bitmap.Config.ARGB_8888) scaled
                else scaled.copy(Bitmap.Config.ARGB_8888, false)
            val bytes = ByteArray(bitmap.byteCount)
            bitmap.copyPixelsToBuffer(ByteBuffer.wrap(bytes))
            val result = LibraryPixels(bytes, w.toLong(), h.toLong(), bitmap.rowBytes.toLong())
            if (bitmap !== scaled) bitmap.recycle()
            if (scaled !== source) scaled.recycle()
            signal.throwIfCanceled()
            return result
        } finally {
            source.recycle()
        }
    }

    private fun videoFrame(uri: Uri, size: Int): Bitmap {
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(context, uri)
            return retriever.getScaledFrameAtTime(-1, MediaMetadataRetriever.OPTION_CLOSEST_SYNC, size, size)
                ?: throw FlutterError("notFound")
        } finally {
            retriever.release()
        }
    }

    fun export(id: String, signal: CancellationSignal): LibraryFile {
        val uri = photoUri(id)
        val name = resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null, signal)
            ?.use { if (it.moveToFirst()) it.getString(0) else null } ?: throw FlutterError("notFound")
        val mime = resolver.getType(uri) ?: "application/octet-stream"
        val extension = File(name).extension.takeIf { it.matches(Regex("[a-zA-Z0-9]{1,12}")) }
            ?: MimeTypeMap.getSingleton().getExtensionFromMimeType(mime) ?: "bin"
        val part = File.createTempFile("photo-", ".part", context.cacheDir)
        val target = File(context.cacheDir, "${part.nameWithoutExtension}-export.$extension")
        try {
            val descriptor = resolver.openAssetFileDescriptor(uri, "r", signal) ?: throw FlutterError("notFound")
            descriptor.use {
                it.createInputStream().use { input ->
                    part.outputStream().use { output ->
                        val bytes = ByteArray(128 * 1024)
                        while (true) {
                            signal.throwIfCanceled()
                            val count = input.read(bytes)
                            if (count < 0) break
                            output.write(bytes, 0, count)
                        }
                    }
                }
            }
            signal.throwIfCanceled()
            if (!part.renameTo(target)) throw IOException("Cannot publish export")
            return LibraryFile(target.path, mime, name)
        } finally {
            part.delete()
        }
    }

    // API 28 has no pending rows. Publish a complete file and wait for indexed dimensions.
    @Suppress("DEPRECATION")
    private suspend fun saveLegacy(source: File, mime: String): Uri {
        val directory = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DCIM), "Moodiary")
        if (!directory.isDirectory && !directory.mkdirs()) throw IOException("Cannot create album")
        val temporary = File.createTempFile(".capture-", ".part", directory)
        val target = File(directory, temporary.nameWithoutExtension.drop(1) + "." + source.extension)
        try {
            source.inputStream().use { input -> temporary.outputStream().use { input.copyTo(it) } }
            if (!temporary.renameTo(target)) throw IOException("Cannot publish capture")
            return suspendCoroutine<Uri?> { continuation ->
                MediaScannerConnection.scanFile(context, arrayOf(target.path), arrayOf(mime)) { _, uri ->
                    continuation.resume(uri)
                }
            } ?: throw FlutterError("unknown")
        } catch (error: Exception) {
            target.delete()
            throw error
        } finally {
            temporary.delete()
        }
    }

    suspend fun save(path: String, video: Boolean): LibraryAsset {
        val source = File(path)
        val collection = if (video) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(source.extension.lowercase())
            ?: if (video) "video/mp4" else "image/jpeg"
        if (Build.VERSION.SDK_INT < 29) return savedAsset(saveLegacy(source, mime))
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, source.name)
            put(MediaStore.MediaColumns.MIME_TYPE, mime)
            put("datetaken", System.currentTimeMillis())
            put(MediaStore.MediaColumns.IS_PENDING, 1)
            put(MediaStore.MediaColumns.RELATIVE_PATH, "DCIM/Moodiary")
        }
        val uri = resolver.insert(collection, values) ?: throw FlutterError("unknown")
        try {
            source.inputStream().use { input ->
                val output = resolver.openOutputStream(uri) ?: throw FlutterError("unknown")
                output.use { input.copyTo(it) }
            }
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            if (resolver.update(uri, values, null, null) == 0) throw FlutterError("unknown")
        } catch (error: Exception) {
            runCatching { resolver.delete(uri, null, null) }
            throw error
        }
        return savedAsset(uri)
    }

    private fun savedAsset(uri: Uri): LibraryAsset {
        return query.page(null, LibraryKind.ALL, 0, 1, null, null, ContentUris.parseId(uri))
            .firstOrNull() ?: throw FlutterError("notFound")
    }
}
