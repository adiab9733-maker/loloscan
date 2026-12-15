package com.loloscan.app

import android.app.Activity
import android.content.ContentResolver
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

/**
 * File access that Flutter plugins do not cover, all through APIs Android
 * grants to the user's explicit choices:
 *  - Storage Access Framework folder picking (internal storage, SD cards,
 *    USB drives, cloud document providers such as Google Drive/OneDrive/
 *    Dropbox apps) and copying the chosen tree into app cache;
 *  - files shared to LoloScan from other apps (ACTION_SEND / SEND_MULTIPLE / VIEW);
 *  - free-space checks and HEIC/HEIF decoding.
 * Nothing here reads another app's private storage.
 */
class FilesBridge(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var pendingTreeResult: MethodChannel.Result? = null
    private val shared = mutableListOf<Map<String, Any?>>()
    var channel: MethodChannel? = null

    companion object {
        const val REQ_TREE = 7311
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickTree" -> pickTree(call.argument<String>("hint"), result)
            "copyTree" -> background(result) {
                copyTree(Uri.parse(call.argument<String>("uri")!!), File(call.argument<String>("dest")!!))
            }
            "freeBytes" -> background(result) { StatFs(call.argument<String>("path")!!).availableBytes }
            "heicToJpeg" -> background(result) {
                heicToJpeg(call.argument<String>("src")!!, call.argument<String>("dest")!!)
            }
            "takeSharedFiles" -> {
                val out = ArrayList(shared)
                shared.clear()
                result.success(out)
            }
            else -> result.notImplemented()
        }
    }

    private fun <T> background(result: MethodChannel.Result, block: () -> T) {
        io.execute {
            try {
                val v = block()
                main.post { result.success(v) }
            } catch (e: Exception) {
                main.post { result.error("io", e.message, null) }
            }
        }
    }

    // ------------------------------------------------------------ folder pick

    private fun pickTree(hint: String?, result: MethodChannel.Result) {
        pendingTreeResult?.error("cancelled", "superseded", null)
        pendingTreeResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
            if (hint != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                // Opens the picker at e.g. Documents/CamScanner when it exists.
                val docId = "primary:$hint"
                putExtra(
                    DocumentsContract.EXTRA_INITIAL_URI,
                    DocumentsContract.buildDocumentUri("com.android.externalstorage.documents", docId),
                )
            }
        }
        activity.startActivityForResult(intent, REQ_TREE)
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQ_TREE) return false
        val r = pendingTreeResult ?: return true
        pendingTreeResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            r.success(null)
            return true
        }
        try {
            activity.contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } catch (_: SecurityException) {
            // Some providers do not offer persistable grants; a one-off read still works.
        }
        r.success(mapOf("uri" to uri.toString(), "name" to treeName(uri)))
        return true
    }

    private fun treeName(tree: Uri): String {
        val id = DocumentsContract.getTreeDocumentId(tree)
        val doc = DocumentsContract.buildDocumentUriUsingTree(tree, id)
        activity.contentResolver.query(doc, arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) return it.getString(0) }
        return id.substringAfterLast(':').substringAfterLast('/')
    }

    /** Copies every file under [tree] into [dest], keeping relative paths. */
    private fun copyTree(tree: Uri, dest: File): List<Map<String, Any?>> {
        val out = mutableListOf<Map<String, Any?>>()
        val rootName = treeName(tree)
        fun walk(docId: String, rel: String) {
            val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, docId)
            val cols = arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                DocumentsContract.Document.COLUMN_MIME_TYPE,
                DocumentsContract.Document.COLUMN_LAST_MODIFIED,
            )
            activity.contentResolver.query(children, cols, null, null, null)?.use { c ->
                while (c.moveToNext()) {
                    val id = c.getString(0)
                    val name = safeName(c.getString(1) ?: continue)
                    val mime = c.getString(2)
                    val modified = if (c.isNull(3)) null else c.getLong(3)
                    val childRel = if (rel.isEmpty()) name else "$rel/$name"
                    if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                        walk(id, childRel)
                    } else if (!name.startsWith(".")) {
                        val target = File(dest, childRel)
                        target.parentFile?.mkdirs()
                        val uri = DocumentsContract.buildDocumentUriUsingTree(tree, id)
                        activity.contentResolver.openInputStream(uri)?.use { input ->
                            FileOutputStream(target).use { input.copyTo(it, 1 shl 16) }
                        }
                        if (modified != null && modified > 0) target.setLastModified(modified)
                        out.add(mapOf("path" to target.absolutePath, "relPath" to "$rootName/$childRel", "modified" to modified))
                    }
                }
            }
        }
        walk(DocumentsContract.getTreeDocumentId(tree), "")
        return out
    }

    private fun safeName(n: String) = n.replace('/', '_').replace("..", "_")

    // -------------------------------------------------------------- sharing

    /** Copies files shared to LoloScan into cache and queues them for Dart. */
    fun handleIntent(intent: Intent?) {
        if (intent == null) return
        val uris = mutableListOf<Uri>()
        when (intent.action) {
            Intent.ACTION_SEND -> intentStream(intent)?.let { uris.add(it) }
            Intent.ACTION_SEND_MULTIPLE -> uris.addAll(intentStreams(intent))
            Intent.ACTION_VIEW -> intent.data?.let { if (it.scheme == ContentResolver.SCHEME_CONTENT || it.scheme == "file") uris.add(it) }
            else -> return
        }
        if (uris.isEmpty()) return
        io.execute {
            val dir = File(activity.cacheDir, "shared/${System.currentTimeMillis()}").apply { mkdirs() }
            val files = uris.mapNotNull { copyShared(it, dir) }
            main.post {
                shared.addAll(files)
                channel?.invokeMethod("sharedFilesAvailable", files.size)
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun intentStream(i: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= 33) i.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        else i.getParcelableExtra(Intent.EXTRA_STREAM)

    @Suppress("DEPRECATION")
    private fun intentStreams(i: Intent): List<Uri> =
        (if (Build.VERSION.SDK_INT >= 33) i.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
        else i.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)) ?: emptyList()

    private fun copyShared(uri: Uri, dir: File): Map<String, Any?>? = try {
        var name = "shared_${System.nanoTime()}"
        activity.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst() && !it.isNull(0)) name = safeName(it.getString(0))
        }
        val target = File(dir, name)
        activity.contentResolver.openInputStream(uri)?.use { input ->
            FileOutputStream(target).use { input.copyTo(it, 1 shl 16) }
        }
        mapOf("path" to target.absolutePath, "relPath" to name, "modified" to null)
    } catch (_: Exception) {
        null
    }

    // ----------------------------------------------------------------- HEIC

    /** Decodes HEIC/HEIF (Android 9+) to a maximum-quality JPEG working copy. */
    private fun heicToJpeg(src: String, dest: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return false
        val bmp = ImageDecoder.decodeBitmap(ImageDecoder.createSource(File(src))) { d, _, _ ->
            d.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
        }
        FileOutputStream(dest).use { bmp.compress(Bitmap.CompressFormat.JPEG, 100, it) }
        bmp.recycle()
        return true
    }
}
