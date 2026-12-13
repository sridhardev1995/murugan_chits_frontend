package com.example.sri_murugan_chits

import android.content.ActivityNotFoundException
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    private val channelName = "sri_murugan/whatsapp"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "sendImage") {
                    val phone = call.argument<String>("phone") ?: ""
                    val path = call.argument<String>("path") ?: ""
                    val text = call.argument<String>("text") ?: ""
                    result.success(sendImageToChat(phone, path, text))
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun sendImageToChat(phone: String, path: String, text: String): Boolean {
        if (phone.isEmpty() || path.isEmpty()) return false

        val uri = try {
            FileProvider.getUriForFile(
                this,
                "$packageName.receipt_provider",
                File(path)
            )
        } catch (e: Exception) {
            return false
        }

        // WhatsApp, then WhatsApp Business
        val packages = listOf("com.whatsapp", "com.whatsapp.w4b")

        for (pkg in packages) {
            try {
                val intent = Intent(Intent.ACTION_SEND).apply {
                    type = "image/png"
                    putExtra(Intent.EXTRA_STREAM, uri)
                    putExtra(Intent.EXTRA_TEXT, text)
                    putExtra("jid", "$phone@s.whatsapp.net")
                    setPackage(pkg)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                startActivity(intent)
                return true
            } catch (e: ActivityNotFoundException) {
                // try next package
            } catch (e: Exception) {
                return false
            }
        }
        return false
    }
}