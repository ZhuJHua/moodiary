package cn.yooss.moodiary_native

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import java.io.ByteArrayOutputStream
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

class ClipboardImageProvider : FileProvider()

class ImageTransfer(private val context: Context) : ImageTransferApi {
    private sealed interface ReadResult {
        data class Ok(val image: TransferredImage) : ReadResult
        data object BudgetExceeded : ReadResult
        data object Unreadable : ReadResult
    }

    private fun readImage(uri: Uri, budget: Int? = null): ReadResult {
        if (uri.scheme != "content") return ReadResult.Unreadable
        val resolver = context.contentResolver
        val mime = resolver.getType(uri)
            ?: MimeTypeMap.getSingleton().getMimeTypeFromExtension(uri.lastPathSegment?.substringAfterLast('.')?.lowercase())
            ?: return ReadResult.Unreadable
        if (!mime.startsWith("image/")) return ReadResult.Unreadable
        var name = "image.${mime.substringAfter('/')}"
        var declaredSize = -1L
        runCatching {
            resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)?.use {
                if (it.moveToFirst()) {
                    if (!it.isNull(0)) name = it.getString(0) ?: name
                    if (!it.isNull(1)) declaredSize = it.getLong(1)
                }
            }
        }
        if (budget != null && declaredSize > budget) return ReadResult.BudgetExceeded
        val bytes = resolver.openInputStream(uri)?.use { stream ->
            if (budget == null) return@use stream.readBytes()
            val out = ByteArrayOutputStream()
            val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
            while (true) {
                val count = stream.read(buffer)
                if (count < 0) break
                if (count > budget - out.size()) return ReadResult.BudgetExceeded
                out.write(buffer, 0, count)
            }
            out.toByteArray()
        } ?: return ReadResult.Unreadable
        return ReadResult.Ok(TransferredImage(bytes, mime, name))
    }

    override suspend fun readContentUri(uri: String): ByteArray? = withContext(Dispatchers.IO) {
        (readImage(Uri.parse(uri)) as? ReadResult.Ok)?.image?.bytes
    }

    override suspend fun readClipboardImages(maxCount: Long?): List<TransferredImage> {
        val limit = (maxCount ?: 20L).coerceIn(0L, 20L).toInt()
        if (limit == 0) return emptyList()
        // Clipboard access must happen while the app is focused, on the UI thread.
        val clip = (context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager).primaryClip
            ?: return emptyList()
        return withContext(Dispatchers.IO) {
            var remaining = 128 * 1024 * 1024
            val images = mutableListOf<TransferredImage>()
            for (index in 0 until clip.itemCount) {
                if (images.size >= limit || remaining == 0) break
                val uri = clip.getItemAt(index).uri ?: continue
                val result = try {
                    readImage(uri, remaining)
                } catch (_: java.io.IOException) {
                    ReadResult.Unreadable
                } catch (_: SecurityException) {
                    ReadResult.Unreadable
                }
                when (result) {
                    is ReadResult.Ok -> {
                        remaining -= result.image.bytes.size
                        images.add(result.image)
                    }
                    ReadResult.BudgetExceeded -> break
                    ReadResult.Unreadable -> continue
                }
            }
            images
        }
    }

    override suspend fun writeClipboardImage(path: String): Boolean {
        val source = File(path)
        val extension = source.extension.lowercase()
        val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(extension)
        if (mime?.startsWith("image/") != true) return false
        return try {
            val uri = withContext(Dispatchers.IO) {
                val directory = File(context.cacheDir, "clipboard").apply { mkdirs() }
                directory.listFiles()?.filter { it.lastModified() < System.currentTimeMillis() - 86400000L }
                    ?.forEach { it.delete() }
                val copy = File.createTempFile("image", ".$extension", directory)
                source.copyTo(copy, overwrite = true)
                FileProvider.getUriForFile(context, "${context.packageName}.clipboard", copy)
            }
            val clip = ClipData.newUri(context.contentResolver, source.name, uri)
            val clipboard = context.getSystemService(ClipboardManager::class.java) ?: return false
            clipboard.setPrimaryClip(clip)
            true
        } catch (_: java.io.IOException) {
            false
        } catch (_: SecurityException) {
            false
        }
    }
}
