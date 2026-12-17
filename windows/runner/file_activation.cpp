#include "file_activation.h"

#include <flutter/standard_method_codec.h>

#include <memory>
#include <string_view>

#include "single_instance_lock.h"
#include "utils.h"

namespace {

constexpr ULONG_PTR kPhotoMessage = 0x414d4501;
constexpr wchar_t kPhotoReceiver[] = L"Cedarflake.Ame.FileActivation.v1";
constexpr size_t kMaxPathBytes = 32767 * 3;

bool IsLocalPhotoPath(std::string_view path) {
  if (path.size() < 5 || path.size() > kMaxPathBytes ||
      path[1] != ':' || (path[2] != '\\' && path[2] != '/') ||
      path.find('\0') != std::string_view::npos ||
      path.find(':', 2) != std::string_view::npos) {
    return false;
  }
  return ((path.front() >= 'A' && path.front() <= 'Z') ||
          (path.front() >= 'a' && path.front() <= 'z')) &&
         ::MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path.data(),
                               static_cast<int>(path.size()), nullptr, 0) > 0;
}

std::string RequestedPhoto() {
  const auto arguments = GetCommandLineArguments();
  if (arguments.size() != 1 || !IsLocalPhotoPath(arguments.front())) {
    return {};
  }
  return arguments.front();
}

bool IsSameApplication(HWND window) {
  if (::GetPropW(window, kPhotoReceiver) != window) return false;
  DWORD pid = 0;
  ::GetWindowThreadProcessId(window, &pid);
  return SingleInstanceLock::IsActivationOwner(pid);
}

BOOL CALLBACK FindReceiver(HWND window, LPARAM result) {
  if (!IsSameApplication(window)) return TRUE;
  *reinterpret_cast<HWND*>(result) = window;
  return FALSE;
}

}  // namespace

bool ForwardPhotoActivation() {
  std::string path = RequestedPhoto();
  if (path.empty()) return true;
  HWND window = nullptr;
  // The first activation may still be constructing the Flutter controller.
  for (int attempt = 0; attempt < 40; ++attempt) {
    ::EnumWindows(FindReceiver, reinterpret_cast<LPARAM>(&window));
    if (window) break;
    ::Sleep(50);
  }
  if (!window || !IsSameApplication(window)) return false;
  COPYDATASTRUCT data{kPhotoMessage, static_cast<DWORD>(path.size()), path.data()};
  DWORD_PTR accepted = 0;
  if (::SendMessageTimeoutW(window, WM_COPYDATA, 0,
                            reinterpret_cast<LPARAM>(&data),
                            SMTO_ABORTIFHUNG | SMTO_BLOCK, 2000, &accepted) &&
      accepted) {
    if (::IsIconic(window)) ::ShowWindowAsync(window, SW_RESTORE);
    ::SetForegroundWindow(window);
    return true;
  }
  return false;
}

FileActivation::FileActivation(HWND window, flutter::BinaryMessenger* messenger)
    : window_(window),
      channel_(messenger, "cedarflake_ame/file_activation",
               &flutter::StandardMethodCodec::GetInstance()),
      pending_path_(RequestedPhoto()) {
  channel_.SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() != "listen") {
      result->NotImplemented();
      return;
    }
    ready_ = true;
    result->Success(flutter::EncodableValue(pending_path_));
    pending_path_.clear();
  });
  ::SetPropW(window_, kPhotoReceiver, window_);
}

FileActivation::~FileActivation() {
  ::RemovePropW(window_, kPhotoReceiver);
  channel_.SetMethodCallHandler(nullptr);
}

bool FileActivation::Receive(const COPYDATASTRUCT* data) {
  if (!data || data->dwData != kPhotoMessage || !data->lpData ||
      data->cbData > kMaxPathBytes) {
    return false;
  }
  const std::string path(static_cast<const char*>(data->lpData), data->cbData);
  if (!IsLocalPhotoPath(path)) return false;
  if (ready_) {
    channel_.InvokeMethod("open", std::make_unique<flutter::EncodableValue>(path));
  } else {
    pending_path_ = path;
  }
  return true;
}
