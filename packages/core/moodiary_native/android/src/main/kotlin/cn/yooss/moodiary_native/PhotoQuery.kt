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

private fun photoDimensions(width: Long, height: Long, rotation: Int) =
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
        "date_modified", "duration",
    )

    private fun query(
        projection: Array<String>, kind: LibraryKind, album: String? = null,
        offset: Long = 0, limit: Long? = null, ids: List<Long>? = null,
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
        if (ids != null) terms.add("_id IN (${ids.joinToString()})")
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
        // Dart names the virtual albums.
        class Group(val name: String, val type: LibraryAlbumType, val newestId: String) { var count = 0L }
        val groups = linkedMapOf<String, Group>()
        query(projection, kind).use { cursor ->
            fun add(id: String, type: LibraryAlbumType) {
                groups.getOrPut(id) { Group("", type, cursor.assetId()) }.count++
            }
            while (cursor.moveToNext()) {
                add("recents", LibraryAlbumType.RECENTS)
                if (kind == LibraryKind.ALL && cursor.getInt(1) == video) add("videos", LibraryAlbumType.VIDEOS)
                if (modern && cursor.getInt(4) != 0) add("favourites", LibraryAlbumType.FAVOURITES)
                if (cursor.isNull(3)) continue
                val bucket = cursor.getString(2) ?: continue
                groups.getOrPut(bucket) {
                    val name = cursor.getString(3)
                    val type = when (name.lowercase()) {
                        "camera" -> LibraryAlbumType.CAMERA
                        "screenshots" -> LibraryAlbumType.SCREENSHOTS
                        else -> LibraryAlbumType.OTHER
                    }
                    Group(name, type, cursor.assetId())
                }.count++
            }
        }
        return groups.map { (id, group) -> LibraryAlbum(id, group.name, group.count, group.newestId, group.type) }
    }

    fun page(album: String?, kind: LibraryKind, offset: Long, limit: Long): List<LibraryAsset> {
        if (offset > Int.MAX_VALUE) return emptyList()
        return query(columns, kind, album, offset, limit).use { assets(it, limit) }
    }

    fun asset(id: Long) = query(columns, LibraryKind.ALL, ids = listOf(id)).use { assets(it, 1) }.firstOrNull()

    fun existing(ids: List<String>): List<String> {
        if (ids.isEmpty()) return ids
        val found = query(arrayOf("_id", "media_type"), LibraryKind.ALL, ids = ids.map { it.substringAfter(':').toLong() })
            .use { cursor -> buildSet { while (cursor.moveToNext()) add(cursor.assetId()) } }
        return ids.filter { it in found }
    }

    private fun assets(cursor: Cursor, limit: Long) = buildList {
        while (size < limit && cursor.moveToNext()) {
            val (width, height) = photoDimensions(cursor.getLong(2), cursor.getLong(3), cursor.getInt(4))
            add(LibraryAsset(cursor.assetId(), cursor.getInt(1) == video, width, height,
                cursor.getLong(5).takeIf { it > 0 } ?: (cursor.getLong(6) * 1000),
                cursor.getLong(7) * 1000, cursor.getLong(8)))
        }
    }
}
