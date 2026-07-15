package com.naveenneog.spend_lens

import android.app.Activity
import android.content.Intent
import android.provider.OpenableColumns
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.pdmodel.encryption.InvalidPasswordException
import com.tom_roush.pdfbox.text.PDFTextStripper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val extractorExecutor = Executors.newSingleThreadExecutor()
    private var pendingPickerResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        PDFBoxResourceLoader.init(applicationContext)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.naveenneog.spendlens/pdf_text",
        ).setMethodCallHandler { call, result ->
            if (call.method != "extractText") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val bytes = call.argument<ByteArray>("bytes")
            val password = call.argument<String?>("password").orEmpty()
            if (bytes == null) {
                result.error("BAD_ARGUMENTS", "PDF bytes were not provided.", null)
                return@setMethodCallHandler
            }

            extractorExecutor.execute {
                try {
                    val text = PDDocument.load(bytes, password).use { document ->
                        PDFTextStripper().apply {
                            sortByPosition = true
                            setShouldSeparateByBeads(false)
                        }.getText(document)
                    }
                    runOnUiThread {
                        if (text.isBlank()) {
                            result.error(
                                "IMAGE_ONLY",
                                "No selectable text was found in the PDF.",
                                null,
                            )
                        } else {
                            result.success(text)
                        }
                    }
                } catch (_: InvalidPasswordException) {
                    runOnUiThread {
                        result.error(
                            "PASSWORD_REQUIRED",
                            "This statement is password protected.",
                            null,
                        )
                    }
                } catch (error: Exception) {
                    runOnUiThread {
                        result.error(
                            "EXTRACTION_FAILED",
                            error.message ?: "The PDF could not be read.",
                            null,
                        )
                    }
                }
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.naveenneog.spendlens/document_picker",
        ).setMethodCallHandler { call, result ->
            if (call.method != "pickPdf") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            if (pendingPickerResult != null) {
                result.error(
                    "PICKER_BUSY",
                    "Another document picker is already open.",
                    null,
                )
                return@setMethodCallHandler
            }
            pendingPickerResult = result
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "application/pdf"
            }
            startActivityForResult(intent, pdfPickerRequestCode)
        }
    }

    @Deprecated("Required by ACTION_OPEN_DOCUMENT on the Flutter activity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pdfPickerRequestCode) return

        val result = pendingPickerResult ?: return
        pendingPickerResult = null
        if (resultCode != Activity.RESULT_OK) {
            result.success(null)
            return
        }

        val uri = data?.data
        if (uri == null) {
            result.error("PICKER_FAILED", "No PDF was selected.", null)
            return
        }

        var displayName = "statement.pdf"
        var sizeBytes: Long? = null
        contentResolver.query(
            uri,
            arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
            null,
            null,
            null,
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                val sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE)
                if (nameIndex >= 0) displayName = cursor.getString(nameIndex)
                if (sizeIndex >= 0 && !cursor.isNull(sizeIndex)) {
                    sizeBytes = cursor.getLong(sizeIndex)
                }
            }
        }
        if (sizeBytes != null && sizeBytes!! > maxPdfBytes) {
            result.error(
                "FILE_TOO_LARGE",
                "This PDF is larger than 25 MB.",
                null,
            )
            return
        }

        extractorExecutor.execute {
            try {
                val bytes = contentResolver.openInputStream(uri)?.use { input ->
                    readPdfBytes(input)
                } ?: throw IllegalStateException("The selected PDF could not be opened.")
                runOnUiThread {
                    result.success(mapOf("name" to displayName, "bytes" to bytes))
                }
            } catch (_: PdfTooLargeException) {
                runOnUiThread {
                    result.error(
                        "FILE_TOO_LARGE",
                        "This PDF is larger than 25 MB.",
                        null,
                    )
                }
            } catch (error: Exception) {
                runOnUiThread {
                    result.error(
                        "PICKER_FAILED",
                        error.message ?: "The selected PDF could not be read.",
                        null,
                    )
                }
            }
        }
    }

    private fun readPdfBytes(input: InputStream): ByteArray {
        val output = ByteArrayOutputStream()
        val buffer = ByteArray(16 * 1024)
        var total = 0L
        while (true) {
            val count = input.read(buffer)
            if (count < 0) break
            total += count
            if (total > maxPdfBytes) throw PdfTooLargeException()
            output.write(buffer, 0, count)
        }
        return output.toByteArray()
    }

    override fun onDestroy() {
        extractorExecutor.shutdownNow()
        super.onDestroy()
    }

    companion object {
        private const val pdfPickerRequestCode = 7001
        private const val maxPdfBytes = 25L * 1024L * 1024L
    }

    private class PdfTooLargeException : Exception()
}
