#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "file_activation.h"
#include "application_update_startup.h"
#include "resource.h"
#include "single_instance_lock.h"
#include "utils.h"

namespace {

int RunFlutterWindow() {
  flutter::DartProject project(L"data");
  // Keep animation frame scheduling independent of the Windows message loop.
  project.set_ui_thread_policy(flutter::UIThreadPolicy::RunOnSeparateThread);
  // Skia avoids the measured Impeller regression on software-rendered Windows.
  project.set_impeller_switch(flutter::ImpellerSwitch::Disabled);
  project.set_dart_entrypoint_arguments(GetCommandLineArguments());

  FlutterWindow window(project);
  if (!window.Create(L"Cedarflake Ame", Win32Window::Point(10, 10),
                     Win32Window::Size(1280, 720))) {
    return EXIT_FAILURE;
  }
  return window.RunMessageLoop() ? EXIT_SUCCESS : EXIT_FAILURE;
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  if (!RunApplicationUpdateStartup()) return EXIT_FAILURE;
  SingleInstanceLock single_instance_lock;
  const auto single_instance_result = single_instance_lock.Acquire();
  if (single_instance_result == SingleInstanceLockResult::kAlreadyRunning) {
    if (ForwardPhotoActivation()) return EXIT_SUCCESS;
    wchar_t message[256] = {};
    if (::LoadStringW(instance, IDS_OPEN_PHOTO_FAILED, message, 256)) {
      ::MessageBoxW(nullptr, message, L"Cedarflake Ame", MB_OK | MB_ICONWARNING);
    }
    return EXIT_FAILURE;
  }
  if (single_instance_result == SingleInstanceLockResult::kFailed) {
    return EXIT_FAILURE;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  const HRESULT com_result =
      ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  if (FAILED(com_result)) {
    return EXIT_FAILURE;
  }

  // Window and engine teardown may dispatch messages that still require COM.
  const int exit_code = RunFlutterWindow();
  ::CoUninitialize();
  return exit_code;
}
