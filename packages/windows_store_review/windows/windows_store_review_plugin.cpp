#include "windows_store_review_plugin.h"

#include <windows.h>

#include <appmodel.h>
#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>
#include <shobjidl_core.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Services.Store.h>
#include <winrt/base.h>

#include <memory>
#include <string>

namespace windows_store_review {
namespace {

using flutter::EncodableValue;
using flutter::MethodCall;
using flutter::MethodResult;
using SharedResult = std::shared_ptr<MethodResult<EncodableValue>>;
namespace winstore = winrt::Windows::Services::Store;

bool IsPackagedProcess() {
  UINT32 length = 0;
  const LONG status = GetCurrentPackageFullName(&length, nullptr);
  return status == ERROR_INSUFFICIENT_BUFFER;
}

bool IsElevatedProcess() {
  HANDLE token = nullptr;
  if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token)) {
    return false;
  }
  TOKEN_ELEVATION elevation{};
  DWORD size = 0;
  const BOOL ok = GetTokenInformation(token, TokenElevation, &elevation,
                                      sizeof(elevation), &size);
  CloseHandle(token);
  return ok && elevation.TokenIsElevated;
}

HWND RootWindow(flutter::PluginRegistrarWindows* registrar) {
  if (registrar == nullptr || registrar->GetView() == nullptr) {
    return nullptr;
  }
  HWND view = registrar->GetView()->GetNativeWindow();
  if (view == nullptr) {
    return nullptr;
  }
  HWND root = GetAncestor(view, GA_ROOT);
  return root != nullptr ? root : view;
}

winstore::StoreContext StoreContextForWindow(HWND hwnd) {
  if (!hwnd || !IsWindow(hwnd) ||
      GetWindowThreadProcessId(hwnd, nullptr) != GetCurrentThreadId()) {
    throw winrt::hresult_error(HRESULT_FROM_WIN32(ERROR_INVALID_WINDOW_HANDLE));
  }
  auto context = winstore::StoreContext::GetDefault();
  auto initialize = context.as<::IInitializeWithWindow>();
  winrt::check_hresult(initialize->Initialize(hwnd));
  return context;
}

std::string StatusName(winstore::StoreRateAndReviewStatus status) {
  switch (status) {
    case winstore::StoreRateAndReviewStatus::Succeeded:
      return "succeeded";
    case winstore::StoreRateAndReviewStatus::CanceledByUser:
      return "canceled";
    case winstore::StoreRateAndReviewStatus::NetworkError:
      return "network";
    case winstore::StoreRateAndReviewStatus::Error:
      return "error";
  }
  return "error";
}

winrt::Windows::Foundation::IAsyncAction ReplyAsync(
    winrt::apartment_context platform_thread, SharedResult result,
    std::string status) {
  try {
    co_await platform_thread;
  } catch (...) {
    co_return;
  }
  result->Success(EncodableValue(status));
}

winrt::fire_and_forget RequestReviewAsync(HWND hwnd, SharedResult result) {
  winrt::apartment_context platform_thread;
  std::string status = "unavailable";
  try {
    if (!IsPackagedProcess() || IsElevatedProcess() || hwnd == nullptr) {
      co_await ReplyAsync(platform_thread, result, status);
      co_return;
    }
    // Store UI must start on the Flutter platform/UI thread.
    auto context = StoreContextForWindow(hwnd);
    auto review = co_await context.RequestRateAndReviewAppAsync();
    status = StatusName(review.Status());
  } catch (...) {
    status = "unavailable";
  }
  co_await ReplyAsync(platform_thread, result, status);
}

}  // namespace

void WindowsStoreReviewPlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows* registrar) {
  auto channel = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      registrar->messenger(), "windows_store_review",
      &flutter::StandardMethodCodec::GetInstance());

  auto plugin = std::make_unique<WindowsStoreReviewPlugin>(registrar);

  channel->SetMethodCallHandler(
      [plugin_pointer = plugin.get()](const auto& call, auto result) {
        plugin_pointer->HandleMethodCall(call, std::move(result));
      });

  registrar->AddPlugin(std::move(plugin));
}

WindowsStoreReviewPlugin::WindowsStoreReviewPlugin(
    flutter::PluginRegistrarWindows* registrar)
    : root_hwnd_(RootWindow(registrar)) {}

WindowsStoreReviewPlugin::~WindowsStoreReviewPlugin() {}

void WindowsStoreReviewPlugin::HandleMethodCall(
    const MethodCall<EncodableValue>& method_call,
    std::unique_ptr<MethodResult<EncodableValue>> result) {
  if (method_call.method_name() == "isAvailable") {
    const bool available =
        IsPackagedProcess() && !IsElevatedProcess() && root_hwnd_ != nullptr;
    result->Success(EncodableValue(available));
    return;
  }
  if (method_call.method_name() == "requestReview") {
    RequestReviewAsync(root_hwnd_, SharedResult(std::move(result)));
    return;
  }
  result->NotImplemented();
}

}  // namespace windows_store_review
