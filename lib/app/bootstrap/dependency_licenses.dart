import "package:flutter/foundation.dart";
import "package:flutter/services.dart";

void registerDependencyLicenses() {
  LicenseRegistry.addLicense(() async* {
    final notices = await rootBundle.loadString(
      "assets/licenses/similarity.txt",
    );
    yield LicenseEntryWithLineBreaks(["Ame similarity engine"], notices);
    final classification = await rootBundle.loadString(
      "assets/licenses/classification_schema.txt",
    );
    yield LicenseEntryWithLineBreaks(["ONNX", "prost", "half"], classification);
    final metadata = await rootBundle.loadString(
      "assets/licenses/metadata.txt",
    );
    yield LicenseEntryWithLineBreaks([
      "img-parts",
      "kamadak-exif",
      "time",
    ], metadata);
    final updates = await rootBundle.loadString(
      "assets/licenses/application_updates.txt",
    );
    yield LicenseEntryWithLineBreaks(["Velopack", "semver"], updates);
  });
}
