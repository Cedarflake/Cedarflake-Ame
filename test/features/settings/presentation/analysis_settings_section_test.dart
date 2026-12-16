import "dart:async";

import "package:cedarflake_ame/app/notifications/ame_notification_controller.dart";
import "package:cedarflake_ame/app/presentation/ame_localizations.dart";
import "package:cedarflake_ame/app/presentation/ame_theme.dart";
import "package:cedarflake_ame/features/library/application/library_classification_configuration.dart";
import "package:cedarflake_ame/features/library/domain/library_classification_configuration.dart";
import "package:cedarflake_ame/features/settings/presentation/widgets/analysis_settings_section.dart";
import "package:cedarflake_ame/features/library/application/library_analysis_control.dart";
import "package:cedarflake_ame/features/library/domain/library_photo_index.dart";
import "package:cedarflake_ame/features/settings/presentation/pages/analysis_results_page.dart";
import "package:cedarflake_ame/features/settings/presentation/widgets/analysis_settings_tool.dart";
import "package:flutter/services.dart";
import "package:flutter/rendering.dart";
import "package:cedarflake_ame/features/settings/presentation/widgets/data_settings_section.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "../../../support/localized_test_app.dart";

void main() {
  testWidgets(
    "stopping automatic analysis keeps results until one confirmed removal",
    (tester) async {
      final first = _Analysis();
      final second = _Analysis();
      final tools = [
        for (final (id, control) in [("first", first), ("second", second)])
          AnalysisSettingsTool(
            id: id,
            icon: Icons.image,
            title: id,
            automatic: id,
            help: id,
            confirm: id,
            impact: id,
            clear: id,
            control: control,
          ),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            libraryClassificationConfigurationProvider.overrideWithValue(null),
          ],
          child: LocalizedTestApp(
            home: Scaffold(
              body: SettingsAnalysisPages(
                tools: tools,
                builder: (open) => SingleChildScrollView(
                  child: Column(
                    children: [
                      AnalysisSettingsSection(tools: tools),
                      DataSettingsSection(openResults: open),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String key) async {
        await tester.ensureVisible(find.byKey(Key(key)));
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }

      await tap("automatic-first");
      expect(first.automatic, isFalse);
      expect(first.status.hasRecords, isTrue);
      expect(second.automatic, isTrue);
      await tap("manage-analysis-results");
      await tap("erase-first");
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(first.status.hasRecords, isTrue);
      await tap("erase-first");
      await tap("confirm-erase-first");
      expect(first.status.hasRecords, isFalse);
      expect(second.status.hasRecords, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(
        tester.widget<Switch>(find.byKey(const Key("automatic-first"))).value,
        isFalse,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      first.dispose();
      second.dispose();
    },
  );

  final menu = find.byKey(const Key("settings-analysis-device"));
  final button = find.descendant(
    of: menu,
    matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
  );
  Finder option(String label) => find.byKey(ValueKey("menu-choice-$label"));

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(option(label));
    await tester.pumpAndSettle();
  }

  testWidgets(
    "selecting a GPU saves its ID and preserves a committed choice after a failed restart",
    (tester) async {
      final pending = Completer<void>();
      final configuration = _Configuration()..pending = pending;
      await _host(tester, configuration);
      expect(find.text(testChinese.analysisDeviceAutomatic), findsOneWidget);
      await choose(tester, _second.name);
      expect(configuration.requested.single, (
        gpuEnabled: true,
        preferredGpuId: _second.id,
      ));
      expect(tester.widget<ButtonStyleButton>(button).onPressed, isNull);
      expect(find.text(testChinese.switchingAnalysisDevice), findsOneWidget);
      pending.complete();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await _host(tester, configuration);
      expect(find.text(_second.name), findsOneWidget);
      await choose(tester, _second.name);
      expect(configuration.requested, hasLength(1));

      configuration.failAfterSave = true;
      await choose(tester, testChinese.analysisDeviceCpu);
      expect(configuration.requested.last, (
        gpuEnabled: false,
        preferredGpuId: null,
      ));
      expect(find.text(testChinese.analysisDeviceCpu), findsOneWidget);
      expect(tester.widget<ButtonStyleButton>(button).onPressed, isNotNull);
      final container = ProviderScope.containerOf(
        tester.element(menu),
        listen: false,
      );
      expect(
        container.read(ameNotificationControllerProvider).current,
        isNotNull,
      );

      configuration.failAfterSave = false;
      await choose(tester, testChinese.analysisDeviceAutomatic);
      expect(configuration.requested.last, (
        gpuEnabled: true,
        preferredGpuId: null,
      ));
      expect(container.read(ameNotificationControllerProvider).current, isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    "a running GPU fallback refreshes the options once and retains the unavailable preference",
    (tester) async {
      final configuration = _Configuration()
        ..preferredGpuId = _second.id
        ..deviceName = _second.name;
      await _host(tester, configuration);
      expect(
        find.text(testChinese.smartAlbumsDevice(_second.name)),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 2));
      expect(configuration.loads, 1);
      configuration
        ..deviceName = "CPU"
        ..availableGpus = const [_first];
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text(testChinese.smartAlbumsDevice("CPU")), findsOneWidget);
      expect(find.text(testChinese.analysisGpuUnavailable), findsOneWidget);
      expect(configuration.requested, isEmpty);
      final probes = configuration.probes;
      await tester.pump(const Duration(seconds: 6));
      expect(configuration.probes, probes);
      expect(configuration.loads, 2);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(option(_second.name), findsNothing);
      expect(option(_first.name), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(configuration.requested, isEmpty);

      await _host(tester, configuration, visible: false);
      configuration
        ..deviceName = _second.name
        ..availableGpus = const [_first, _second];
      await _host(tester, configuration);
      expect(find.text(_second.name), findsOneWidget);
      expect(configuration.requested, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    "a late device check cannot replace a newer CPU choice or poll hidden settings",
    (tester) async {
      final oldDevice = Completer<String?>();
      final configuration = _Configuration()
        ..deviceName = _first.name
        ..probeGate = oldDevice;
      await _host(tester, configuration);
      await _host(tester, configuration, visible: false);
      await tester.pump(const Duration(seconds: 6));
      expect(configuration.probes, 0);
      await _host(tester, configuration);
      await tester.pump(const Duration(seconds: 2));
      expect(configuration.probes, 1);
      configuration.deviceName = "CPU";
      await choose(tester, testChinese.analysisDeviceCpu);
      final loads = configuration.loads;
      oldDevice.complete(_second.name);
      await tester.pumpAndSettle();
      expect(configuration.loads, loads);
      expect(find.text(testChinese.analysisDeviceCpu), findsOneWidget);
      expect(find.text(testChinese.smartAlbumsDevice("CPU")), findsOneWidget);
    },
  );

  testWidgets(
    "automatic mode on a CPU-only system offers only supported choices",
    (tester) async {
      final configuration = _Configuration()
        ..availableGpus = const []
        ..deviceName = "CPU";
      await _host(tester, configuration);
      expect(find.text(testChinese.analysisDeviceAutomatic), findsOneWidget);
      expect(find.text(testChinese.smartAlbumsDevice("CPU")), findsOneWidget);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(option(testChinese.analysisDeviceAutomatic), findsOneWidget);
      expect(option(testChinese.analysisDeviceCpu), findsOneWidget);
      expect(
        find.byWidgetPredicate((widget) => widget is PopupMenuItem<Object>),
        findsNWidgets(2),
      );
      await tester.tap(option(testChinese.analysisDeviceCpu));
      await tester.pumpAndSettle();
      expect(configuration.requested.single.gpuEnabled, isFalse);
    },
  );

  for (final locale in ameSupportedLocales) {
    testWidgets("an unavailable GPU can be replaced at 150% in $locale", (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1100, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final configuration = _Configuration()
        ..preferredGpuId = _second.id
        ..availableGpus = const [_first]
        ..deviceName = "CPU";
      await _host(tester, configuration, locale: locale, scale: 1.5);
      final strings = tester.element(menu).l10n;
      final label = tester.renderObject<RenderParagraph>(
        find.text(strings.analysisGpuUnavailable),
      );
      expect(label.didExceedMaxLines, isFalse);
      await choose(tester, _first.name);
      expect(configuration.requested.single.preferredGpuId, _first.id);
      expect(find.text(_first.name), findsOneWidget);
    });
  }
}

const _first = (id: "adapter-5", name: "Integrated GPU");
const _second = (id: "adapter-2", name: "Discrete GPU");

Future<void> _host(
  WidgetTester tester,
  _Configuration configuration, {
  bool visible = true,
  Locale locale = ameChineseLocale,
  double scale = 1,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        libraryClassificationConfigurationProvider.overrideWithValue(
          configuration,
        ),
      ],
      child: LocalizedTestApp(
        locale: locale,
        theme: buildAmeTheme(locale: locale),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Visibility(
            visible: visible,
            maintainState: true,
            child: const SizedBox(width: 980, child: AnalysisSettingsSection()),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _Configuration implements LibraryClassificationConfiguration {
  bool enabled = true;
  String? preferredGpuId;
  String? deviceName;
  List<LibraryClassificationGpu> availableGpus = const [_first, _second];
  bool failAfterSave = false;
  final requested = <({bool gpuEnabled, String? preferredGpuId})>[];
  Completer<void>? pending;
  Completer<String?>? probeGate;
  int probes = 0;
  int loads = 0;

  @override
  Future<String?> currentDeviceName() async {
    probes++;
    final gate = probeGate;
    if (gate != null) return gate.future;
    return deviceName;
  }

  @override
  Future<LibraryClassificationAcceleration> loadAcceleration() async {
    loads++;
    return LibraryClassificationAcceleration(
      gpuEnabled: enabled,
      preferredGpuId: preferredGpuId,
      availableGpus: availableGpus,
      deviceName: deviceName,
    );
  }

  @override
  Future<LibraryClassificationAcceleration> changeAcceleration({
    required bool gpuEnabled,
    String? preferredGpuId,
  }) async {
    requested.add((gpuEnabled: gpuEnabled, preferredGpuId: preferredGpuId));
    await pending?.future;
    enabled = gpuEnabled;
    this.preferredGpuId = preferredGpuId;
    if (failAfterSave) {
      throw StateError("The replacement worker could not open");
    }
    return loadAcceleration();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Analysis extends ChangeNotifier implements LibraryAnalysisControl {
  @override
  bool get checked => true;
  @override
  bool automatic = true;
  @override
  LibraryIndexProgress status = const LibraryIndexProgress(
    LibraryIndexStage.finished,
    hasRecords: true,
  );
  @override
  Future<void> inspect() async {}
  @override
  Future<void> enable({bool retry = false}) async {
    automatic = true;
    notifyListeners();
  }

  @override
  Future<void> disable({bool clear = false}) async {
    automatic = false;
    if (clear) status = const LibraryIndexProgress(LibraryIndexStage.off);
    notifyListeners();
  }
}
