package com.naveenneog.spend_lens

import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.pdmodel.encryption.InvalidPasswordException
import com.tom_roush.pdfbox.text.PDFTextStripper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val extractorExecutor = Executors.newSingleThreadExecutor()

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
    }

    override fun onDestroy() {
        extractorExecutor.shutdownNow()
        super.onDestroy()
    }
}
