import "dart:io";

import "package:flutter/foundation.dart";
import "package:flutter/services.dart";

import "../../application/ports/library_platform_actions.dart";
import "windows_shell_open.dart";
import "windows_shell_reveal.dart";

class WindowsLibraryPlatformActions implements LibraryPlatformActions {
  const WindowsLibraryPlatformActions()
    : _revealShellItem = revealWindowsShellItem;

  @visibleForTesting
  WindowsLibraryPlatformActions.withRevealer(this._revealShellItem);

  final Future<void> Function(String path) _revealShellItem;

  @override
  Future<void> copyText(String value) {
    return Clipboard.setData(ClipboardData(text: value));
  }

  @override
  Future<void> revealDirectory(String path) async {
    await _revealPath(path);
  }

  @override
  Future<void> revealLibraryFolder(String rootPath, String relativePath) async {
    final separator = Platform.pathSeparator;
    final root = rootPath.replaceAll(RegExp(r"[\\/]+$"), "");
    final relative = relativePath
        .split(RegExp(r"[\\/]"))
        .where((component) => component.isNotEmpty)
        .join(separator);
    await _revealPath("$root$separator$relative");
  }

  @override
  Future<void> revealFile(String path) async {
    await _revealPath(path);
  }

  @override
  Future<void> openFileWithDefaultApplication(String path) {
    return openWindowsFileWithDefaultApplication(_explorerCompatiblePath(path));
  }

  @override
  Future<void> chooseApplicationForFile(String path) {
    return chooseWindowsApplicationForFile(_explorerCompatiblePath(path));
  }

  Future<void> _revealPath(String path) {
    final shellPath = _explorerCompatiblePath(path);
    return _revealShellItem(shellPath);
  }
}

String _explorerCompatiblePath(String path) {
  if (path.startsWith(r"\\?\UNC\")) {
    return r"\\" + path.substring(8);
  }
  if (path.startsWith(r"\\?\")) {
    return path.substring(4);
  }
  return path;
}
