#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>

#include "flutter_power_channel.h"
#include "file_activation.h"
#include "flutter_image_clipboard.h"
#include "flutter_diagnostic_environment.h"
#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void InitializeSystemThemeChannel();
  void NotifySystemAccentColor();

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      system_theme_channel_;
  std::unique_ptr<FlutterPowerChannel> power_channel_;
  std::unique_ptr<FileActivation> file_activation_;
  std::unique_ptr<FlutterImageClipboard> image_clipboard_;
  std::unique_ptr<FlutterDiagnosticEnvironment> diagnostic_environment_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
