package cn.yooss.mhaptics

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding

class MhapticsPlugin : FlutterPlugin, ActivityAware {
    private var haptics: Haptics? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        haptics = Haptics(binding.applicationContext).also {
            HapticsApi.setUp(binding.binaryMessenger, it)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        HapticsApi.setUp(binding.binaryMessenger, null)
        haptics?.activity = null
        haptics = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        haptics?.activity = binding.activity
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() {
        haptics?.activity = null
    }

    override fun onDetachedFromActivity() {
        haptics?.activity = null
    }
}
