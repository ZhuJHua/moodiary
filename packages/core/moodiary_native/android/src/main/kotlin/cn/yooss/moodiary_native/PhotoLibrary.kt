package cn.yooss.moodiary_native

import android.Manifest.permission.READ_EXTERNAL_STORAGE
import android.Manifest.permission.READ_MEDIA_IMAGES
import android.Manifest.permission.READ_MEDIA_VIDEO
import android.Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED
import android.Manifest.permission.WRITE_EXTERNAL_STORAGE
import android.app.Activity
import android.app.Application
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.database.ContentObserver
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.os.OperationCanceledException
import android.provider.MediaStore
import android.provider.Settings
import android.system.ErrnoException
import android.system.OsConstants
import io.flutter.plugin.common.PluginRegistry
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.FileNotFoundException
import java.io.IOException

private fun photoFailure(error: Exception): FlutterError {
    val code = when (error) {
        is FlutterError -> return error
        is OperationCanceledException, is CancellationException -> "cancelled"
        is FileNotFoundException -> "notFound"
        is SecurityException -> "noAccess"
        is IOException -> if ((error.cause as? ErrnoException)?.errno == OsConstants.ENOSPC ||
            error.message?.contains("ENOSPC") == true) "noSpace" else "unknown"
        else -> "unknown"
    }
    return FlutterError(code, error.message)
}

internal class PhotoLibrary(private val context: Context, private val events: PhotoLibraryEvents) :
    PhotoLibraryApi, PluginRegistry.RequestPermissionsResultListener, Application.ActivityLifecycleCallbacks {
    var activity: Activity? = null
    private val application = context.applicationContext as Application
    private val query = PhotoQuery(context)
    private val transfers = PhotoTransfers(context, query)
    private val decoders = Dispatchers.IO.limitedParallelism(4)
    private val signals = mutableMapOf<Long, CancellationSignal>()
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val preferences by lazy { context.getSharedPreferences("photo_library", Context.MODE_PRIVATE) }
    private var pending: CompletableDeferred<Unit>? = null
    private val sdk = Build.VERSION.SDK_INT
    private val reads = if (sdk >= 33) listOf(READ_MEDIA_IMAGES, READ_MEDIA_VIDEO) else listOf(READ_EXTERNAL_STORAGE)

    private fun granted(permission: String) = context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    override fun access(): LibraryAccess = when {
        reads.all(::granted) -> LibraryAccess.FULL
        reads.any(::granted) || (sdk >= 34 && granted(READ_MEDIA_VISUAL_USER_SELECTED)) -> LibraryAccess.LIMITED
        !preferences.getBoolean("asked", false) -> LibraryAccess.NOT_DETERMINED
        reads.any { activity?.shouldShowRequestPermissionRationale(it) == true } -> LibraryAccess.DENIED
        else -> LibraryAccess.DENIED_FOREVER
    }

    private suspend fun ask(permissions: List<String>) {
        val host = activity ?: throw FlutterError("noAccess")
        val wait = CompletableDeferred<Unit>()
        pending = wait
        try {
            host.requestPermissions(permissions.toTypedArray(), REQUEST)
            wait.await()
        } finally {
            if (pending === wait) pending = null
        }
    }

    override suspend fun request(): LibraryAccess {
        pending?.let { it.await(); return access() }
        if (access() != LibraryAccess.FULL) {
            ask(if (sdk >= 34) reads + READ_MEDIA_VISUAL_USER_SELECTED else reads)
            preferences.edit().putBoolean("asked", true).apply()
            changed(true)
        }
        return access()
    }

    override suspend fun presentLimitedPicker() {
        if (access() != LibraryAccess.LIMITED) return
        if (sdk >= 34) request() else openSettings()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST) return false
        pending?.complete(Unit)
        return true
    }

    fun finish() { pending?.completeExceptionally(FlutterError("cancelled")) }

    override fun openSettings() {
        context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + context.packageName))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    private var lastAccess: LibraryAccess? = null
    private val handler = Handler(Looper.getMainLooper())
    private var accessChanged = false
    private val notify = Runnable {
        val changed = accessChanged
        accessChanged = false
        scope.launch { runCatching { events.changed(changed) } }
    }
    private val observer = object : ContentObserver(handler) {
        override fun onChange(selfChange: Boolean) = changed(false)
    }

    override fun observe() {
        if (lastAccess != null) return
        lastAccess = access()
        context.contentResolver.registerContentObserver(MediaStore.Files.getContentUri("external"), true, observer)
        context.contentResolver.registerContentObserver(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, true, observer)
        context.contentResolver.registerContentObserver(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, true, observer)
        application.registerActivityLifecycleCallbacks(this)
    }

    private fun changed(permission: Boolean) {
        if (lastAccess == null) return
        accessChanged = accessChanged || permission
        if (permission) lastAccess = access()
        handler.removeCallbacks(notify)
        handler.postDelayed(notify, 150)
    }

    override fun onActivityResumed(activity: Activity) {
        if (activity !== this.activity) return
        val current = access()
        if (current != lastAccess || current == LibraryAccess.LIMITED) changed(true)
    }
    override fun onActivityCreated(activity: Activity, state: Bundle?) {}
    override fun onActivityStarted(activity: Activity) {}
    override fun onActivityPaused(activity: Activity) {}
    override fun onActivityStopped(activity: Activity) {}
    override fun onActivitySaveInstanceState(activity: Activity, state: Bundle) {}
    override fun onActivityDestroyed(activity: Activity) {}

    fun detach() {
        finish()
        if (lastAccess != null) {
            lastAccess = null
            context.contentResolver.unregisterContentObserver(observer)
            application.unregisterActivityLifecycleCallbacks(this)
        }
        handler.removeCallbacks(notify)
        signals.values.forEach { it.cancel() }
        scope.cancel()
    }

    private suspend fun <T> read(dispatcher: CoroutineDispatcher = Dispatchers.IO, block: () -> T): T {
        if (access() !in listOf(LibraryAccess.FULL, LibraryAccess.LIMITED)) throw FlutterError("noAccess")
        try {
            return withContext(dispatcher) { block() }
        } catch (error: Exception) { throw photoFailure(error) }
    }

    override suspend fun albums(kind: LibraryKind) = read { query.albums(kind) }

    override suspend fun page(album: String?, kind: LibraryKind, offset: Long, limit: Long, fromMs: Long?, untilMs: Long?) =
        read { query.page(album, kind, offset, limit, fromMs, untilMs) }

    override fun cancel(token: Long) { signals[token]?.cancel() }

    private suspend fun <T> transfer(token: Long, dispatcher: CoroutineDispatcher = Dispatchers.IO, block: (CancellationSignal) -> T): T {
        val signal = CancellationSignal()
        signals[token] = signal
        try {
            return read(dispatcher) {
                signal.throwIfCanceled()
                block(signal)
            }
        } finally {
            signals.remove(token)
        }
    }

    override suspend fun thumbnail(id: String, size: Long, exact: Boolean, token: Long) =
        transfer(token, decoders) { transfers.thumbnail(id, size.toInt(), exact, it) }

    override suspend fun cache(ids: List<String>, size: Long, exact: Boolean, start: Boolean) {}

    override suspend fun exportFile(id: String, token: Long) =
        transfer(token) { transfers.export(id, it) }

    override suspend fun save(path: String, isVideo: Boolean): LibraryAsset {
        if (sdk < 29 && !granted(WRITE_EXTERNAL_STORAGE)) {
            pending?.await()
            ask(listOf(WRITE_EXTERNAL_STORAGE))
            if (!granted(WRITE_EXTERNAL_STORAGE)) throw FlutterError("noAccess")
        }
        try {
            return withContext(Dispatchers.IO) { transfers.save(path, isVideo) }
        } catch (error: Exception) { throw photoFailure(error) }
    }

    private companion object { const val REQUEST = 0x4d54 }
}
