import "library_place.dart";

enum LibraryDateField { capture, created, modified }

class LibraryNumberRange {
  const LibraryNumberRange({this.minimum, this.maximum});

  final int? minimum;
  final int? maximum;

  @override
  int get hashCode => Object.hash(minimum, maximum);

  @override
  bool operator ==(Object other) =>
      other is LibraryNumberRange &&
      minimum == other.minimum &&
      maximum == other.maximum;
}

class LibraryDateRange {
  const LibraryDateRange({
    this.field = LibraryDateField.capture,
    this.start,
    this.end,
  });

  final LibraryDateField field;
  final String? start;
  final String? end;

  @override
  int get hashCode => Object.hash(field, start, end);

  @override
  bool operator ==(Object other) =>
      other is LibraryDateRange &&
      field == other.field &&
      start == other.start &&
      end == other.end;
}

enum LibraryQualityIssue { softFocus, underexposed, overexposed, small }

typedef LibraryQualityFilter = ({LibraryQualityIssue issue, int cursor});

class LibraryMetadataFilter {
  const LibraryMetadataFilter({
    this.extensions = const [],
    this.bytes = const LibraryNumberRange(),
    this.width = const LibraryNumberRange(),
    this.height = const LibraryNumberRange(),
    this.date = const LibraryDateRange(),
    this.cameraText = "",
    this.imageText = "",
    this.imageTextCursor,
    this.quality,
    this.place,
  });

  final List<String> extensions;
  final LibraryNumberRange bytes;
  final LibraryNumberRange width;
  final LibraryNumberRange height;
  final LibraryDateRange date;
  final String cameraText;
  final String imageText;
  final int? imageTextCursor;
  final LibraryQualityFilter? quality;
  final LibraryPlaceFilter? place;

  LibraryMetadataFilter copyWith({
    List<String>? extensions,
    LibraryNumberRange? bytes,
    LibraryNumberRange? width,
    LibraryNumberRange? height,
    LibraryDateRange? date,
    String? cameraText,
    String? imageText,
    int? imageTextCursor,
    LibraryQualityFilter? quality,
    bool clearQuality = false,
    LibraryPlaceFilter? place,
    bool clearPlace = false,
  }) => LibraryMetadataFilter(
    extensions: extensions ?? this.extensions,
    bytes: bytes ?? this.bytes,
    width: width ?? this.width,
    height: height ?? this.height,
    date: date ?? this.date,
    cameraText: cameraText ?? this.cameraText,
    imageText: imageText ?? this.imageText,
    quality: clearQuality ? null : quality ?? this.quality,
    place: clearPlace ? null : place ?? this.place,
    imageTextCursor: imageText?.trim().isEmpty == true
        ? null
        : imageTextCursor ?? this.imageTextCursor,
  );

  LibraryMetadataFilter get normalized => LibraryMetadataFilter(
    extensions: List.unmodifiable(
      extensions
          .map(
            (value) =>
                value.trim().replaceFirst(RegExp(r"^\.+"), "").toLowerCase(),
          )
          .where((value) => value.isNotEmpty)
          .toSet()
          .toList()
        ..sort(),
    ),
    bytes: bytes,
    width: width,
    height: height,
    date: date.start == null && date.end == null
        ? const LibraryDateRange()
        : date,
    cameraText: cameraText.trim(),
    imageText: imageText.trim(),
    quality: quality,
    place: place,
    imageTextCursor: imageText.trim().isEmpty ? null : imageTextCursor,
  );

  bool get isActive => normalized != const LibraryMetadataFilter();

  @override
  int get hashCode => Object.hash(
    Object.hashAll(extensions),
    bytes,
    width,
    height,
    date,
    cameraText,
    imageText,
    imageTextCursor,
    quality,
    place,
  );

  @override
  bool operator ==(Object other) =>
      other is LibraryMetadataFilter &&
      extensions.length == other.extensions.length &&
      extensions.asMap().entries.every(
        (entry) => entry.value == other.extensions[entry.key],
      ) &&
      bytes == other.bytes &&
      width == other.width &&
      height == other.height &&
      date == other.date &&
      cameraText == other.cameraText &&
      imageText == other.imageText &&
      imageTextCursor == other.imageTextCursor &&
      quality == other.quality &&
      place == other.place;
}
