import "dart:async";

import "package:flutter/services.dart";

class AmeFileActivation {
  AmeFileActivation() {
    _channel.setMethodCallHandler(_receive);
    unawaited(_listen());
  }

  static const _channel = MethodChannel("cedarflake_ame/file_activation");
  final _paths = StreamController<String>();
  bool _received = false;

  Stream<String> get paths => _paths.stream;

  bool get _acceptsInitialReply => !_received && !_paths.isClosed;

  Future<void> _listen() async {
    try {
      final path = await _channel.invokeMethod<String>("listen");
      if (_acceptsInitialReply && path != null && path.isNotEmpty) {
        _paths.add(path);
      }
    } on MissingPluginException {
      // Non-Windows test hosts have no shell activation source.
      if (_acceptsInitialReply) unawaited(_paths.close());
    } on PlatformException catch (error, stack) {
      if (_acceptsInitialReply) _paths.addError(error, stack);
    }
  }

  Future<void> _receive(MethodCall call) async {
    if (call.method == "open" && call.arguments is String && !_paths.isClosed) {
      _received = true;
      _paths.add(call.arguments as String);
    }
  }

  void dispose() {
    _channel.setMethodCallHandler(null);
    unawaited(_paths.close());
  }
}
