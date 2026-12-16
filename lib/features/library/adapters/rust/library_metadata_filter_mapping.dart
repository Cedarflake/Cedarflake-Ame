import "../../../../src/rust/domain/gallery_metadata_filter.dart" as rust;
import "../../../../src/rust/domain/photo_quality.dart" as photo;
import "../../domain/library_metadata_filter.dart";
import "rust_library_places.dart";

rust.GalleryMetadataFilter mapLibraryMetadataFilter(
  LibraryMetadataFilter filter,
) => rust.GalleryMetadataFilter(
  extensions: filter.extensions,
  bytes: _toRange(filter.bytes),
  width: _toRange(filter.width),
  height: _toRange(filter.height),
  date: rust.GalleryDateRange(
    field: switch (filter.date.field) {
      LibraryDateField.capture => rust.GalleryDateField.capture,
      LibraryDateField.created => rust.GalleryDateField.created,
      LibraryDateField.modified => rust.GalleryDateField.modified,
    },
    start: filter.date.start,
    end: filter.date.end,
  ),
  cameraText: filter.cameraText,
  imageText: filter.imageText,
  quality: switch (filter.quality) {
    null => null,
    final q => photo.QualityFilter(
      issue: switch (q.issue) {
        LibraryQualityIssue.softFocus => photo.QualityIssue.softFocus,
        LibraryQualityIssue.underexposed => photo.QualityIssue.underexposed,
        LibraryQualityIssue.overexposed => photo.QualityIssue.overexposed,
        LibraryQualityIssue.small => photo.QualityIssue.small,
      },
      cursor: BigInt.from(q.cursor),
    ),
  },
  place: switch (filter.place) {
    null => null,
    final place => mapLibraryPlaceFilter(place),
  },
  imageTextCursor: filter.imageTextCursor == null
      ? null
      : BigInt.from(filter.imageTextCursor!),
);

LibraryMetadataFilter mapRustMetadataFilter(
  rust.GalleryMetadataFilter filter,
) => LibraryMetadataFilter(
  extensions: filter.extensions,
  bytes: _fromRange(filter.bytes),
  width: _fromRange(filter.width),
  height: _fromRange(filter.height),
  date: LibraryDateRange(
    field: switch (filter.date.field) {
      rust.GalleryDateField.capture => LibraryDateField.capture,
      rust.GalleryDateField.created => LibraryDateField.created,
      rust.GalleryDateField.modified => LibraryDateField.modified,
    },
    start: filter.date.start,
    end: filter.date.end,
  ),
  cameraText: filter.cameraText,
  imageText: filter.imageText,
  imageTextCursor: filter.imageTextCursor?.toInt(),
  place: switch (filter.place) {
    null => null,
    final selected => (
      area: mapRustPlace(selected.area),
      cursor: selected.cursor.toInt(),
    ),
  },
  quality: switch (filter.quality) {
    null => null,
    final q => (
      issue: switch (q.issue) {
        photo.QualityIssue.softFocus => LibraryQualityIssue.softFocus,
        photo.QualityIssue.underexposed => LibraryQualityIssue.underexposed,
        photo.QualityIssue.overexposed => LibraryQualityIssue.overexposed,
        photo.QualityIssue.small => LibraryQualityIssue.small,
      },
      cursor: q.cursor.toInt(),
    ),
  },
);

rust.GalleryNumberRange _toRange(LibraryNumberRange range) =>
    rust.GalleryNumberRange(
      minimum: range.minimum == null ? null : BigInt.from(range.minimum!),
      maximum: range.maximum == null ? null : BigInt.from(range.maximum!),
    );

LibraryNumberRange _fromRange(rust.GalleryNumberRange range) =>
    LibraryNumberRange(
      minimum: range.minimum?.toInt(),
      maximum: range.maximum?.toInt(),
    );
