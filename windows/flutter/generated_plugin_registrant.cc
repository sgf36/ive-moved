//
//  Generated file. Do not edit.
//

// clang-format off

#include "generated_plugin_registrant.h"

#include <desktop_drop/desktop_drop_plugin.h>
#include <file_selector_windows/file_selector_windows.h>
#include <in_app_purchase_msstore/in_app_purchase_ms_store_plugin_c_api.h>
#include <url_launcher_windows/url_launcher_windows.h>
#include <windows_store_review/windows_store_review_plugin_c_api.h>

void RegisterPlugins(flutter::PluginRegistry* registry) {
  DesktopDropPluginRegisterWithRegistrar(
      registry->GetRegistrarForPlugin("DesktopDropPlugin"));
  FileSelectorWindowsRegisterWithRegistrar(
      registry->GetRegistrarForPlugin("FileSelectorWindows"));
  InAppPurchaseMsStorePluginCApiRegisterWithRegistrar(
      registry->GetRegistrarForPlugin("InAppPurchaseMsStorePluginCApi"));
  UrlLauncherWindowsRegisterWithRegistrar(
      registry->GetRegistrarForPlugin("UrlLauncherWindows"));
  WindowsStoreReviewPluginCApiRegisterWithRegistrar(
      registry->GetRegistrarForPlugin("WindowsStoreReviewPluginCApi"));
}
