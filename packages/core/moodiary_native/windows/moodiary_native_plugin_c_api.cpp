#include "include/moodiary_native/moodiary_native_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "moodiary_native_plugin.h"

void MoodiaryNativePluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  moodiary_native::MoodiaryNativePlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}
