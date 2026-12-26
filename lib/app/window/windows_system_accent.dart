import "dart:async";

import "package:flutter/services.dart";

import "../presentation/ports/ame_system_accent.dart";

class WindowsSystemAccent implements AmeSystemAccent {
  const WindowsSystemAccent();

  static const _channel = MethodChannel("cedarflake_ame/system_theme");

  // The desktop channel accepts one handler per engine.
  static final _events = StreamController<Color?>.broadcast(
    sync: true,
    onListen: () => _channel.setMethodCallHandler(_changed),
    onCancel: () => _channel.setMethodCallHandler(null),
  );

  static Future<Object?> _changed(MethodCall call) async {
    if (call.method == "accentColorChanged") {
      _events.add(_readAccentColor(call.arguments));
    }
    return null;
  }

  @override
  Stream<Color?> get changes => _events.stream;

  @override
  Future<Color?> read() async {
    try {
      return _readAccentColor(
        await _channel.invokeMethod<Object?>("getAccentColor"),
      );
    } on Object {
      return null;
    }
  }
}

Color? _readAccentColor(Object? packedColor) {
  if (packedColor is! num || !packedColor.isFinite) {
    return null;
  }
  final value = packedColor.toInt();
  if (value < 0 || value > 0xFFFFFFFF) {
    return null;
  }
  return Color.fromARGB(
    255,
    (value >> 16) & 0xFF,
    (value >> 8) & 0xFF,
    value & 0xFF,
  );
}
