import "dart:async";

import "package:cedarflake_ame/app/window/ame_file_activation.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  for (final failure in [
    PlatformException(code: "activation_failed"),
    MissingPluginException(),
  ]) {
    testWidgets("an open event supersedes a late ${failure.runtimeType}", (
      tester,
    ) async {
      final shell = _Shell(tester);
      await shell.open("first.jpg");
      await shell.failInitial(failure);
      await shell.open("second.jpg");
      expect(shell.paths, ["first.jpg", "second.jpg"]);
      expect(shell.errors, isEmpty);
      expect(shell.done, isFalse);
    });
  }

  testWidgets("shutdown retires the pending initial reply", (tester) async {
    final shell = _Shell(tester);
    shell.activation.dispose();
    await shell.failInitial();
    expect(shell.done, isTrue);
    expect(shell.errors, isEmpty);
  });

  testWidgets("a current failure leaves subsequent opens available", (
    tester,
  ) async {
    final shell = _Shell(tester);
    await shell.failInitial();
    await shell.open("retry.png");
    expect(
      shell.errors.single,
      isA<PlatformException>().having(
        (error) => error.code,
        "code",
        "activation_failed",
      ),
    );
    expect(shell.paths, ["retry.png"]);
  });
}

class _Shell {
  _Shell(this.tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) {
      expect(call.method, "listen");
      return initial.future;
    });
    activation = AmeFileActivation();
    activation.paths.listen(
      paths.add,
      onError: errors.add,
      onDone: () => done = true,
    );
    addTearDown(() {
      activation.dispose();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _channel,
        null,
      );
    });
  }

  static const _channel = MethodChannel("cedarflake_ame/file_activation");
  final WidgetTester tester;
  final initial = Completer<String>();
  late final AmeFileActivation activation;
  final paths = <String>[];
  final errors = <Object>[];
  bool done = false;

  Future<void> open(String path) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(MethodCall("open", path)),
      null,
    );
    await tester.pump();
  }

  Future<void> failInitial([Object? failure]) async {
    initial.completeError(
      failure ?? PlatformException(code: "activation_failed"),
    );
    await tester.pump();
  }
}
