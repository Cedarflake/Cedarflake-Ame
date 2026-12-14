import "dart:io";

import "../../application/ports/library_file_operations.dart";

class WindowsFileOperationPlatform implements LibraryFileOperationPlatform {
  const WindowsFileOperationPlatform(this._ownerHandle);

  final int _ownerHandle;

  @override
  Future<BigInt> ownerWindow() async => BigInt.from(_ownerHandle);

  @override
  Future<void> openRecycleBin() async {
    await Process.start("explorer.exe", [
      "shell:RecycleBinFolder",
    ], mode: ProcessStartMode.detached);
  }
}
