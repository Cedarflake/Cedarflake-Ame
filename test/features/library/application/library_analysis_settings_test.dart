import "package:cedarflake_ame/features/library/application/library_analysis_settings.dart";
import "package:cedarflake_ame/features/library/application/library_classification_configuration.dart";
import "package:cedarflake_ame/features/library/application/library_classification_lifecycle.dart";
import "package:cedarflake_ame/features/library/application/library_exact_analysis_scheduler.dart";
import "package:cedarflake_ame/features/library/application/library_model_activation.dart";
import "package:cedarflake_ame/features/library/application/library_model_installation.dart";
import "package:cedarflake_ame/features/library/application/library_similar_analysis_scheduler.dart";
import "package:cedarflake_ame/features/library/application/ports/library_analysis_service.dart";
import "package:cedarflake_ame/features/library/application/ports/library_model_installation.dart";
import "package:cedarflake_ame/features/library/domain/library_analysis_settings.dart";
import "package:cedarflake_ame/features/library/domain/library_classification_configuration.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  for (final target in [
    LibraryAnalysisFeature.smart,
    LibraryAnalysisFeature.search,
  ]) {
    test("resuming a first download keeps only $target selected", () async {
      final preferences = _Preferences();
      final transfer = _Transfer();
      final configuration = _Configuration();
      Future<LibraryAnalysisSettings> open() async {
        final settings = LibraryAnalysisSettings(
          service: preferences,
          enabled: await preferences.load(),
          exact: _Exact(),
          similar: _Similar(),
          lifecycle: _Lifecycle(),
          configuration: configuration,
          installation: LibraryModelInstallation(transfer),
        );
        addTearDown(() async {
          await settings.close();
          await settings.installation.close();
          settings.installation.dispose();
        });
        return settings;
      }

      final first = await open();
      await first.initialize();
      await first.download(target);
      expect(transfer.pending, isTrue);
      expect(first.isActive(target), isFalse);
      final restored = await open();
      await restored.installation.recover(activateLibraryModel(configuration));
      await restored.initialize();
      expect(transfer.pending, isFalse);
      expect(LibraryAnalysisFeature.values.where(restored.isActive).toSet(), {
        LibraryAnalysisFeature.exact,
        LibraryAnalysisFeature.similar,
        target,
      });
    });
  }

  test(
    "a failed setup still permits clearing stored classifications",
    () async {
      final preferences = _Preferences();
      final installation = LibraryModelInstallation(_Transfer());
      final settings = LibraryAnalysisSettings(
        service: preferences,
        enabled: await preferences.load(),
        exact: _Exact(),
        similar: _Similar(),
        lifecycle: _Lifecycle(),
        configuration: _Configuration()..fail = true,
        installation: installation,
      );
      addTearDown(() async {
        await settings.close();
        await installation.close();
        installation.dispose();
      });
      await settings.initialize();
      final control = settings[LibraryAnalysisFeature.smart];
      await control.inspect();
      expect(control.status.hasRecords, isTrue);
      await control.disable(clear: true);
      expect(preferences.cleared, LibraryAnalysisFeature.smart);
      expect(control.status.hasRecords, isFalse);
      expect(
        await preferences.load(),
        isNot(contains(LibraryAnalysisFeature.smart)),
      );
    },
  );
}

class _Exact extends Fake implements LibraryExactAnalysisScheduler {
  @override
  void setPaused(bool value) {}
}

class _Similar extends Fake implements LibrarySimilarAnalysisScheduler {
  @override
  void setAutomatic(bool value) {}
}

class _Lifecycle extends Fake implements LibraryClassificationLifecycle {
  @override
  Future<T> changeConfiguration<T>(Future<T> Function() change) => change();
}

class _Preferences implements LibraryAnalysisService {
  final enabled = LibraryAnalysisFeature.values.toSet();
  LibraryAnalysisFeature? cleared;
  @override
  Future<Set<LibraryAnalysisFeature>> load() async => {...enabled};
  @override
  Future<LibraryAnalysisInventory> inventory(
    LibraryAnalysisFeature kind,
  ) async => (hasRecords: cleared != kind, count: cleared != kind ? 3 : 0);
  @override
  Future<void> change(
    LibraryAnalysisFeature kind,
    LibraryAnalysisChange command,
  ) async {
    if (command == LibraryAnalysisChange.clear) cleared = kind;
    if (command == LibraryAnalysisChange.enable) {
      enabled.add(kind);
    } else {
      enabled.remove(kind);
    }
  }
}

class _Settings extends Fake implements LibraryClassificationSettings {
  @override
  bool get installationSelected => false;
}

class _Configuration extends Fake
    implements LibraryClassificationConfiguration {
  bool fail = false;
  @override
  Future<LibraryClassificationSettings> load() async => _Settings();
  @override
  Future<LibraryClassificationSettings> loadNavigation() async {
    if (fail) throw StateError("unavailable");
    return load();
  }

  @override
  Future<void> enableManagedInstallation({
    required String operationId,
    required LibraryClassificationSettings observed,
    required Future<void> Function() commitInstallation,
  }) => commitInstallation();
}

class _Transfer implements LibraryModelInstallationService {
  bool pending = false;
  @override
  LibraryModelInstallationSession create() => _Download(this);
  @override
  Future<LibraryModelInstallationSession?> recover() async =>
      pending ? _Download(this) : null;
}

class _Download extends Fake implements LibraryModelInstallationSession {
  _Download(this.transfer);
  final _Transfer transfer;
  @override
  Future<void> prepare() async {
    if (!transfer.pending) {
      transfer.pending = true;
      throw StateError("interrupted after download admission");
    }
  }

  @override
  Future<void> commit() async {
    transfer.pending = false;
  }

  @override
  void dispose() {}
}
