import "dart:ffi";
import "dart:io";
import "dart:isolate";

import "package:flutter/services.dart";

Future<void> openWindowsFileWithDefaultApplication(String path) {
  return _openWindowsFile(path, _FileOpenAction.defaultApplication);
}

Future<void> chooseWindowsApplicationForFile(String path) {
  return _openWindowsFile(path, _FileOpenAction.chooseApplication);
}

enum _FileOpenAction { defaultApplication, chooseApplication }

Future<void> _openWindowsFile(String path, _FileOpenAction action) async {
  if (!Platform.isWindows) {
    throw UnsupportedError(
      "Opening files in external applications requires Windows",
    );
  }
  if (path.isEmpty || path.contains("\u0000")) {
    throw ArgumentError.value(path, "path", "Expected a nonempty file path");
  }
  final result = await Isolate.run(
    () => _WindowsFileLauncher().open(path, action),
  );
  const cancelled = 0x800704c7;
  if (result < 0 && result.toUnsigned(32) != cancelled) {
    throw PlatformException(
      code: "windows_shell_open_failed",
      message: "Windows could not open the requested file",
      details: {"hresult": result.toUnsigned(32).toRadixString(16)},
    );
  }
}

class _WindowsFileLauncher {
  final _ole32 = DynamicLibrary.open("ole32.dll");
  final _shell32 = DynamicLibrary.open("shell32.dll");
  final _kernel32 = DynamicLibrary.open("kernel32.dll");

  late final _initialize = _ole32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Uint32),
        int Function(Pointer<Void>, int)
      >("CoInitializeEx");
  late final _uninitialize = _ole32
      .lookupFunction<Void Function(), void Function()>("CoUninitialize");
  late final _allocate = _ole32
      .lookupFunction<
        Pointer<Void> Function(UintPtr),
        Pointer<Void> Function(int)
      >("CoTaskMemAlloc");
  late final _free = _ole32
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >("CoTaskMemFree");
  late final _lastError = _kernel32
      .lookupFunction<Uint32 Function(), int Function()>("GetLastError");
  late final _attributes = _kernel32
      .lookupFunction<
        Uint32 Function(Pointer<Uint16>),
        int Function(Pointer<Uint16>)
      >("GetFileAttributesW");

  static const _outOfMemory = -2147024882;

  int open(String path, _FileOpenAction action) {
    const apartmentThreaded = 2;
    const disableOle1Dde = 4;
    final lastError = _lastError;
    // Keep COM initialization, invocation and retirement on one worker thread.
    final initialized = _initialize(
      nullptr,
      apartmentThreaded | disableOle1Dde,
    );
    if (initialized < 0) return initialized;
    try {
      final units = path.codeUnits;
      final name = _allocate(
        (units.length + 1) * sizeOf<Uint16>(),
      ).cast<Uint16>();
      if (name == nullptr) return _outOfMemory;
      try {
        final buffer = name.asTypedList(units.length + 1);
        buffer.setAll(0, units);
        buffer[units.length] = 0;
        final attributes = _attributes(name);
        if (attributes == 0xffffffff) return _hresultFromWin32(lastError());
        const directory = 0x10;
        const errorDirectory = 267;
        if ((attributes & directory) != 0) {
          return _hresultFromWin32(errorDirectory);
        }
        return switch (action) {
          _FileOpenAction.defaultApplication => _openDefault(name),
          _FileOpenAction.chooseApplication => _chooseApplication(name),
        };
      } finally {
        _free(name.cast());
      }
    } finally {
      _uninitialize();
    }
  }

  int _openDefault(Pointer<Uint16> path) {
    final execute = _shell32
        .lookupFunction<
          Int32 Function(Pointer<_ShellExecuteInfo>),
          int Function(Pointer<_ShellExecuteInfo>)
        >("ShellExecuteExW");
    final info = _allocate(
      sizeOf<_ShellExecuteInfo>(),
    ).cast<_ShellExecuteInfo>();
    if (info == nullptr) return _outOfMemory;
    try {
      info
          .cast<Uint8>()
          .asTypedList(sizeOf<_ShellExecuteInfo>())
          .fillRange(0, sizeOf<_ShellExecuteInfo>(), 0);
      const noAsync = 0x100;
      const noErrorUi = 0x400;
      const logUsage = 0x04000000;
      const showNormal = 1;
      // The worker has no message loop and retires after the launch completes.
      info.ref
        ..cbSize = sizeOf<_ShellExecuteInfo>()
        ..fMask = noAsync | noErrorUi | logUsage
        ..lpFile = path
        ..nShow = showNormal;
      if (execute(info) == 0) return _hresultFromWin32(_lastError());
      return 0;
    } finally {
      _free(info.cast());
    }
  }

  int _chooseApplication(Pointer<Uint16> path) {
    final openWith = _shell32
        .lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<_OpenAsInfo>),
          int Function(Pointer<Void>, Pointer<_OpenAsInfo>)
        >("SHOpenWithDialog");
    final info = _allocate(sizeOf<_OpenAsInfo>()).cast<_OpenAsInfo>();
    if (info == nullptr) return _outOfMemory;
    try {
      const execute = 0x4;
      // OAIF_EXEC opens this file without requesting an association change.
      info.ref
        ..pcszFile = path
        ..pcszClass = nullptr
        ..oaifInFlags = execute;
      return openWith(nullptr, info);
    } finally {
      _free(info.cast());
    }
  }
}

int _hresultFromWin32(int error) {
  if (error == 0) return -2147467259;
  return (0x80070000 | (error & 0xffff)).toSigned(32);
}

final class _ShellExecuteInfo extends Struct {
  @Uint32()
  external int cbSize;

  @Uint32()
  external int fMask;

  external Pointer<Void> hwnd;
  external Pointer<Uint16> lpVerb;
  external Pointer<Uint16> lpFile;
  external Pointer<Uint16> lpParameters;
  external Pointer<Uint16> lpDirectory;

  @Int32()
  external int nShow;

  external Pointer<Void> hInstApp;
  external Pointer<Void> lpIDList;
  external Pointer<Uint16> lpClass;
  external Pointer<Void> hkeyClass;

  @Uint32()
  external int dwHotKey;

  external Pointer<Void> hIcon;
  external Pointer<Void> hProcess;
}

final class _OpenAsInfo extends Struct {
  external Pointer<Uint16> pcszFile;
  external Pointer<Uint16> pcszClass;

  @Uint32()
  external int oaifInFlags;
}
