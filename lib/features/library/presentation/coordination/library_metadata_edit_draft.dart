import "dart:convert";

import "../../domain/library_asset.dart";
import "../../domain/library_file_operations.dart";
import "library_metadata_filter_draft.dart";

enum CaptureChange { keep, set, earlier, later }

enum MetadataInput { date, clock, days, hours, minutes, make, model, artist }

class LibraryMetadataEditDraft {
  LibraryMetadataEditDraft({LibraryAsset? asset}) : camera = asset?.camera {
    final capture = asset?.captureTime?.localTime;
    if (capture != null && capture.length >= 19) {
      fields[MetadataInput.date] = capture.substring(0, 10);
      fields[MetadataInput.clock] = capture.substring(11, 19);
    }
  }

  final LibraryCameraMetadata? camera;
  final fields = <MetadataInput, String>{};
  bool removePrivate = false;
  CaptureChange change = CaptureChange.keep;

  String text(MetadataInput input) => fields[input]?.trim() ?? "";

  bool valid(MetadataInput input) {
    final value = text(input);
    return switch (input) {
      MetadataInput.date => parseLibraryFilterDate(value) != null,
      MetadataInput.clock => RegExp(
        r"^(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d$",
      ).hasMatch(value),
      MetadataInput.days || MetadataInput.hours || MetadataInput.minutes =>
        value.isEmpty ||
            (RegExp(r"^[0-9]{1,7}$").hasMatch(value) &&
                int.parse(value) <=
                    switch (input) {
                      MetadataInput.hours => 23,
                      MetadataInput.minutes => 59,
                      _ => 0x7fffffff ~/ (24 * 60),
                    }),
      _ =>
        utf8.encode(value).length <= 128 &&
            !RegExp(r"[\x00-\x1f\x7f-\x9f]").hasMatch(value),
    };
  }

  int? get shift {
    if (change != CaptureChange.earlier && change != CaptureChange.later) {
      return null;
    }
    const parts = [
      MetadataInput.days,
      MetadataInput.hours,
      MetadataInput.minutes,
    ];
    if (!parts.every(valid)) return null;
    int number(MetadataInput input) => int.tryParse(text(input)) ?? 0;
    final amount =
        (number(MetadataInput.days) * 24 + number(MetadataInput.hours)) * 60 +
        number(MetadataInput.minutes);
    if (amount == 0 || amount > 0x7fffffff) return null;
    return change == CaptureChange.earlier ? -amount : amount;
  }

  LibraryMetadataEdit? get edit {
    if (removePrivate) return const LibraryMetadataEdit.removePrivate();
    String? field(MetadataInput input) =>
        text(input).isEmpty ? null : text(input);
    const labels = [
      MetadataInput.make,
      MetadataInput.model,
      MetadataInput.artist,
    ];
    if (!labels.every(valid)) return null;
    String? capture;
    switch (change) {
      case CaptureChange.keep:
        if (labels.every((label) => text(label).isEmpty)) return null;
      case CaptureChange.set:
        if (!valid(MetadataInput.date) || !valid(MetadataInput.clock)) {
          return null;
        }
        capture = "${text(MetadataInput.date)}T${text(MetadataInput.clock)}";
      case CaptureChange.earlier || CaptureChange.later:
        if (shift == null) return null;
    }
    return LibraryMetadataEdit.fields(
      captureTime: capture,
      shiftMinutes: shift,
      cameraMake: field(MetadataInput.make),
      cameraModel: field(MetadataInput.model),
      artist: field(MetadataInput.artist),
    );
  }
}

LibraryAsset? selectedMetadataSource(
  LibraryFileSelection selection,
  Iterable<LibraryAsset> visible,
) {
  switch (selection) {
    case LibraryFilesAtLocations(locations: [final target]):
      return visible
          .where(
            (asset) =>
                asset.locationId == target.locationId &&
                asset.sourceGeneration == target.sourceGeneration &&
                asset.assetId == target.assetId,
          )
          .firstOrNull;
    case LibraryFilesInGallery(:final selection)
        when !selection.allMatching && selection.assetIds.length == 1:
      return visible
          .where((asset) => asset.selectionId == selection.assetIds.single)
          .firstOrNull;
    default:
      return null;
  }
}
