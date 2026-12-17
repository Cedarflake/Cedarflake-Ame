#ifndef RUNNER_FILE_ACTIVATION_H_
#define RUNNER_FILE_ACTIVATION_H_

#include <windows.h>

#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <string>

bool ForwardPhotoActivation();

class FileActivation {
 public:
  FileActivation(HWND window, flutter::BinaryMessenger* messenger);
  ~FileActivation();
  bool Receive(const COPYDATASTRUCT* data);

 private:
  HWND window_;
  flutter::MethodChannel<flutter::EncodableValue> channel_;
  std::string pending_path_;
  bool ready_ = false;
};

#endif  // RUNNER_FILE_ACTIVATION_H_
