package com.identixia.identixia_facesdk

import android.content.Context
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Base64
import com.identixia.facesdk.engine.FaceImage
import java.io.File

internal object ImageLoader {
    fun open(context: Context, imageBase64: String?, imageUri: String?): FaceImage {
        val b64 = imageBase64?.trim().orEmpty()
        if (b64.isNotEmpty()) {
            val raw = Base64.decode(b64, Base64.DEFAULT)
            return FaceImage.fromJpeg(raw)
        }
        val uri = imageUri?.trim().orEmpty()
        if (uri.isEmpty()) {
            throw IllegalArgumentException("imageBase64 or imageUri required")
        }
        val path = when {
            uri.startsWith("file://") -> Uri.parse(uri).path ?: ""
            uri.startsWith("/") -> uri
            else -> uri
        }
        if (path.isNotEmpty() && File(path).isFile) {
            return FaceImage.fromFile(path)
        }
        context.contentResolver.openInputStream(Uri.parse(uri))?.use { stream ->
            val bytes = stream.readBytes()
            if (bytes.isNotEmpty()) return FaceImage.fromJpeg(bytes)
        }
        val bitmap = BitmapFactory.decodeFile(path)
            ?: throw IllegalArgumentException("Could not decode image")
        return FaceImage.fromBitmap(bitmap)
    }
}