import "package:flutter_riverpod/misc.dart";

import "../../features/library/adapters/platform/windows_file_operation_platform.dart";
import "../../features/library/adapters/rust/rust_library_file_operations.dart";
import "../../features/library/application/library_file_operations.dart";
import "../../src/rust/domain/file_operation_exports.dart"
    show FileReportLabels;
import "../presentation/l10n/generated/app_localizations.dart"
    show AppLocalizations;
import "platform_dialog_language.dart";

FileReportLabels _reportLabels(AppLocalizations strings) => FileReportLabels(
  title: strings.fileReportTitle,
  time: strings.fileReportTime,
  folder: strings.fileReportFolder,
  selected: strings.fileReportSelected,
  intro: strings.fileReportIntro,
  source: strings.fileReportSource,
  result: strings.fileReportResult,
  skipped: strings.fileReportSkipped,
  reason: strings.fileReportReason,
  notStarted: strings.fileReportNotStarted,
  renamed: strings.fileReportRenamed,
  failed: strings.fileReportFailed,
  cancelled: strings.fileReportCancelled,
  pending: strings.fileReportPending,
  copied: strings.fileReportCopied,
  unknown: strings.fileReportUnknown,
  actual: strings.fileReportActual,
  planned: strings.fileReportPlanned,
  details: strings.fileReportDetails,
  missingDate: strings.fileReportMissingDate,
  albumPending: strings.fileReportAlbumPending,
  missingAlbum: strings.fileReportMissingAlbum,
  multipleAlbums: strings.fileReportMultipleAlbums,
  missingCategory: strings.fileReportMissingCategory,
  missingFolder: strings.fileReportMissingFolder,
  unavailable: strings.fileReportUnavailable,
  changed: strings.fileReportChanged,
  sameTarget: strings.fileReportSameTarget,
  invalidName: strings.fileReportInvalidName,
  invalidFolder: strings.fileReportInvalidFolder,
);

List<Override> libraryFileBindings(int ownerHandle) => [
  libraryFileOperationsProvider.overrideWith(
    (ref) => RustLibraryFileOperations(
      WindowsFileOperationPlatform(ownerHandle),
      () => _reportLabels(platformDialogLanguage(ref)),
    ),
  ),
];

final libraryFileRequirements = <ProviderListenable<Object?>>[
  libraryFileOperationsProvider,
];
