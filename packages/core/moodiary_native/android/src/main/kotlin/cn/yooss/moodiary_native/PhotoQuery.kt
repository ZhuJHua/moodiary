package cn.yooss.moodiary_native

import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.database.Cursor
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import android.provider.MediaStore.Files.FileColumns as Column

internal fun photoDimensions(width: Long, height: Long, rotation: Int) =
    if (rotation % 180 != 0) height to width else width to height

internal fun photoUri(id: String): Uri {
    val collection = if (id.startsWith("v:")) MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
    return ContentUris.withAppendedId(collection, id.substringAfter(':').toLong())
}

internal class PhotoQuery(context: Context) {
    private val resolver = context.contentResolver
    private val files = MediaStore.Files.getContentUri("external")
    private val modern = Build.VERSION.SDK_INT >= 30
    private val image = Column.MEDIA_TYPE_IMAGE
    private val video = Column.MEDIA_TYPE_VIDEO
    // Screenshots and saved images often have no capture time.
    private val taken = "COALESCE(NULLIF(MAX(datetaken,0),0),date_added*1000)"
    private val columns = arrayOf(
        "_id", "media_type", "width", "height", "orientation", "datetaken", "date_added",
        "date_modified", "duration", "mime_type",
    ) + if (modern) arrayOf("is_favorite") else emptyArray()

    private fun query(
        projection: Array<String>, kind: LibraryKind, album: String? = null,
        offset: Long = 0, limit: Long? = null, from: Long? = null, until: Long? = null,
        id: Long? = null,
    ): Cursor {
        val terms = mutableListOf(when (kind) {
            LibraryKind.ALL -> "media_type IN ($image,$video)"
            LibraryKind.IMAGE -> "media_type = $image"
            LibraryKind.VIDEO -> "media_type = $video"
        })
        val args = mutableListOf<String>()
        when (album) {
            null, "recents" -> Unit
            "videos" -> terms.add("media_type = $video")
            "favourites" -> terms.add("is_favorite = 1")
            else -> {
                terms.add("bucket_id = ?")
                args.add(album)
            }
        }
        if (id != null) {
            terms.add("_id = ?")
            args.add(id.toString())
        }
        // The expression has no column affinity, so a bound string would never compare as a number.
        if (from != null) terms.add("$taken >= $from")
        if (until != null) terms.add("$taken < $until")
        val bundle = Bundle().apply {
            putString(ContentResolver.QUERY_ARG_SQL_SELECTION, terms.joinToString(" AND "))
            putStringArray(ContentResolver.QUERY_ARG_SQL_SELECTION_ARGS, args.toTypedArray())
            putString(ContentResolver.QUERY_ARG_SQL_SORT_ORDER, "$taken DESC, _id DESC")
            if (limit != null) {
                putInt(ContentResolver.QUERY_ARG_LIMIT, limit.toInt())
                putInt(ContentResolver.QUERY_ARG_OFFSET, offset.toInt())
            }
        }
        // Before R, MediaProvider reads its SQL limit from the URI.
        val uri = if (modern || limit == null) files else files.buildUpon()
            .appendQueryParameter("limit", "$offset,$limit").build()
        return resolver.query(uri, projection, bundle, null) ?: throw FlutterError("unknown")
    }

    private fun Cursor.assetId() = (if (getInt(1) == video) "v:" else "i:") + getLong(0)

    fun albums(kind: LibraryKind): List<LibraryAlbum> {
        val projection = arrayOf("_id", "media_type", "bucket_id", "bucket_display_name") +
            if (modern) arrayOf("is_favorite") else emptyArray()
        // Virtual albums take their titles from the app locale in Dart.
        val groups = linkedMapOf<String, LibraryAlbum>()
        query(projection, kind).use { cursor ->
            fun add(id: String, name: String, type: LibraryAlbumType) {
                val group = groups[id]
                groups[id] = group?.copy(count = group.count + 1) ?:
                    LibraryAlbum(id, name, 1, cursor.assetId(), type)
            }
            while (cursor.moveToNext()) {
                add("recents", "", LibraryAlbumType.RECENTS)
                if (kind == LibraryKind.ALL && cursor.getInt(1) == video) {
                    add("videos", "", LibraryAlbumType.VIDEOS)
                }
                if (modern && cursor.getInt(4) != 0) add("favourites", "", LibraryAlbumType.FAVOURITES)
                val name = cursor.getString(3) ?: continue
                val bucket = cursor.getString(2) ?: continue
                val type = when (name.lowercase()) {
                    "camera" -> LibraryAlbumType.CAMERA
                    "screenshots" -> LibraryAlbumType.SCREENSHOTS
                    else -> LibraryAlbumType.OTHER
                }
                add(bucket, name, type)
            }
        }
        return groups.values.toList()
    }

    fun page(album: String?, kind: LibraryKind, offset: Long, limit: Long, from: Long?, until: Long?,
             id: Long? = null): List<LibraryAsset> {
        if (offset > Int.MAX_VALUE) return emptyList()
        return query(columns, kind, album, offset, limit, from, until, id).use { cursor ->
            buildList {
                while (size < limit && cursor.moveToNext()) {
                    val (width, height) = photoDimensions(cursor.getLong(2), cursor.getLong(3), cursor.getInt(4))
                    add(LibraryAsset(cursor.assetId(), cursor.getInt(1) == video, width, height,
                        cursor.getLong(5).takeIf { it > 0 } ?: (cursor.getLong(6) * 1000),
                        cursor.getLong(7) * 1000, cursor.getLong(8), modern && cursor.getInt(10) != 0,
                        true, cursor.getString(9)))
                }
            }
        }
    }
}
