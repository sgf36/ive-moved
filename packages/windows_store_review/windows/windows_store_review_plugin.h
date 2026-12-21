#ifndef FLUTTER_PLUGIN_WINDOWS_STORE_REVIEW_PLUGIN_H_
#define FLUTTER_PLUGIN_WINDOWS_STORE_REVIEW_PLUGIN_H_

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>

#include <Windows.h>

#include <memory>

namespace windows_store_review {

class WindowsStoreReviewPlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar);

  explicit WindowsStoreReviewPlugin(flutter::PluginRegistrarWindows* registrar);

  virtual ~WindowsStoreReviewPlugin();

  WindowsStoreReviewPlugin(const WindowsStoreReviewPlugin&) = delete;
  WindowsStoreReviewPlugin& operator=(const WindowsStoreReviewPlugin&) = delete;

  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

 private:
  HWND root_hwnd_;
};

}  // namespace windows_store_review

#endif  // FLUTTER_PLUGIN_WINDOWS_STORE_REVIEW_PLUGIN_H_
