package com.example.gosika_ecommerce_app

import android.Manifest
import android.content.ContentValues
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

class MainActivity : FlutterActivity() {
    private companion object {
        const val GALLERY_CHANNEL = "com.gosika.app/chat_gallery"
        const val WRITE_STORAGE_PERMISSION_REQUEST = 7421
    }

    private data class PendingImageSave(
        val bytes: ByteArray,
        val result: MethodChannel.Result,
    )

    private var pendingImageSave: PendingImageSave? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, GALLERY_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != "saveChatImage") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                val imageBytes = call.argument<ByteArray>("imageBytes")
                if (imageBytes == null || imageBytes.isEmpty()) {
                    result.error("invalid_image", "Image data is empty.", null)
                    return@setMethodCallHandler
                }
                if (pendingImageSave != null) {
                    result.error("save_in_progress", "An image save is already in progress.", null)
                    return@setMethodCallHandler
                }

                val pending = PendingImageSave(imageBytes, result)
                if (
                    Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
                    checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) !=
                    PackageManager.PERMISSION_GRANTED
                ) {
                    pendingImageSave = pending
                    requestPermissions(
                        arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                        WRITE_STORAGE_PERMISSION_REQUEST,
                    )
                } else {
                    saveImageToGallery(pending)
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != WRITE_STORAGE_PERMISSION_REQUEST) return

        val pending = pendingImageSave ?: return
        pendingImageSave = null
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            saveImageToGallery(pending)
        } else {
            pending.result.error(
                "permission_denied",
                "Storage permission was denied.",
                null,
            )
        }
    }

    private fun saveImageToGallery(pending: PendingImageSave) {
        val imageType = detectImageType(pending.bytes)
        val name = "gosika_chat_${System.currentTimeMillis()}.${imageType.extension}"
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, name)
            put(MediaStore.Images.Media.MIME_TYPE, imageType.mimeType)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(
                    MediaStore.Images.Media.RELATIVE_PATH,
                    "${Environment.DIRECTORY_PICTURES}/Gosika",
                )
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }
        }

        var imageUri: Uri? = null
        try {
            val uri = contentResolver.insert(
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                values,
            ) ?: throw IOException("Could not create a gallery image.")
            imageUri = uri
            contentResolver.openOutputStream(uri)?.use { output ->
                output.write(pending.bytes)
            } ?: throw IOException("Could not open the gallery image.")

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val publishedValues = ContentValues().apply {
                    put(MediaStore.Images.Media.IS_PENDING, 0)
                }
                if (contentResolver.update(uri, publishedValues, null, null) == 0) {
                    throw IOException("Could not publish the gallery image.")
                }
            }
            pending.result.success(uri.toString())
        } catch (error: IOException) {
            imageUri?.let { contentResolver.delete(it, null, null) }
            pending.result.error("save_failed", "Could not save the image to Gallery.", null)
        } catch (error: SecurityException) {
            imageUri?.let { contentResolver.delete(it, null, null) }
            pending.result.error("save_failed", "Could not save the image to Gallery.", null)
        }
    }

    private fun detectImageType(bytes: ByteArray): ImageType {
        if (hasSignature(bytes, byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47))) {
            return ImageType("image/png", "png")
        }
        if (hasSignature(bytes, byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte()))) {
            return ImageType("image/jpeg", "jpg")
        }
        if (
            bytes.size >= 12 &&
            String(bytes, 0, 4, Charsets.US_ASCII) == "RIFF" &&
            String(bytes, 8, 4, Charsets.US_ASCII) == "WEBP"
        ) {
            return ImageType("image/webp", "webp")
        }
        if (
            hasSignature(bytes, "GIF87a".toByteArray()) ||
            hasSignature(bytes, "GIF89a".toByteArray())
        ) {
            return ImageType("image/gif", "gif")
        }
        return ImageType("image/jpeg", "jpg")
    }

    private fun hasSignature(bytes: ByteArray, signature: ByteArray): Boolean {
        return bytes.size >= signature.size &&
            signature.indices.all { bytes[it] == signature[it] }
    }

    private data class ImageType(
        val mimeType: String,
        val extension: String,
    )
}
