package ir.mohammadjafaripour.soundify

import android.os.Build
import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ir.mohammadjafaripour.soundify/device",
        ).setMethodCallHandler { call, result ->
            if (call.method == "status") {
                result.success(mapOf("emulator" to isEmulator(), "rootSignals" to hasRootSignals()))
            } else {
                result.notImplemented()
            }
        }
    }

    private fun isEmulator(): Boolean =
        Build.FINGERPRINT.startsWith("generic") ||
            Build.FINGERPRINT.contains("emulator", ignoreCase = true) ||
            Build.MODEL.contains("Emulator", ignoreCase = true) ||
            Build.MODEL.contains("sdk_gphone", ignoreCase = true) ||
            Build.PRODUCT.startsWith("sdk") ||
            Build.HARDWARE in setOf("goldfish", "ranchu", "vbox86")

    private fun hasRootSignals(): Boolean {
        if (Build.TAGS?.contains("test-keys") == true) return true
        val commonLocations = listOf(
            "/system/bin/su",
            "/system/xbin/su",
            "/sbin/su",
            "/su/bin/su",
            "/system/app/Superuser.apk",
            "/data/adb/magisk",
        )
        return commonLocations.any { File(it).exists() }
    }
}
