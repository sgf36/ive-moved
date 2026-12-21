#include "include/windows_store_review/windows_store_review_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "windows_store_review_plugin.h"

void WindowsStoreReviewPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  windows_store_review::WindowsStoreReviewPlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}
