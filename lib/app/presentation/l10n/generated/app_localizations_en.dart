// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get editPhotoMetadata => 'Edit metadata';

  @override
  String get metadataSaveCopy => 'Save copies';

  @override
  String get metadataPrivate => 'Remove private data';

  @override
  String get metadataEditOriginal =>
      'Edit original files without keeping copies';

  @override
  String get metadataUpdateOriginal => 'Edit originals';

  @override
  String get metadataOriginal => 'Original';

  @override
  String get metadataOriginalUnavailable =>
      'Can’t edit this file directly. Check whether it’s in use or save a copy.';

  @override
  String get metadataOriginalFormats =>
      'JPEG and still PNG up to 64 MiB per file.';

  @override
  String get metadataEditHelp =>
      'Fill in only the fields to change. Saving removes embedded thumbnails and maker notes.';

  @override
  String get metadataRemoves => 'Removed';

  @override
  String get metadataRemovedFields =>
      'Capture time, location, camera details, author, comments and other descriptive metadata';

  @override
  String get metadataKeeps => 'Kept';

  @override
  String get metadataKeptFields =>
      'Image content, orientation, color profile and filename';

  @override
  String get metadataCopyFormats =>
      'JPEG and still PNG up to 64 MiB. Duplicate names are numbered.';

  @override
  String get metadataArtist => 'Artist';

  @override
  String get metadataKeepTime => 'Keep existing time';

  @override
  String get metadataSetTime => 'Set date and time';

  @override
  String get metadataEarlier => 'Shift earlier';

  @override
  String get metadataLater => 'Shift later';

  @override
  String get metadataTime => 'Time';

  @override
  String get metadataDayCount => 'Days';

  @override
  String get metadataHourCount => 'Hours';

  @override
  String get metadataMinuteCount => 'Minutes';

  @override
  String get metadataInvalidTime => 'Enter a 24-hour time such as 14:30:00.';

  @override
  String get metadataInvalidShift =>
      'Enter a duration with 0–23 hours and 0–59 minutes.';

  @override
  String get metadataShiftHint =>
      'Shift each capture time by the same amount. Files without a capture time are skipped.';

  @override
  String get metadataTextInvalid =>
      'Shorten the text and remove any control characters.';

  @override
  String get metadataInvalid =>
      'Couldn’t read or write the metadata. Changes weren’t saved.';

  @override
  String get metadataUnsupported =>
      'Choose a JPEG or still PNG file no larger than 64 MiB.';

  @override
  String get metadataNoTime =>
      'No capture time found. Choose Set date and time.';

  @override
  String get filePatternSave => 'Save template';

  @override
  String get filePatternName => 'Template name';

  @override
  String get filePatternReplace => 'Replace template';

  @override
  String get filePatternConflict =>
      'A template with this name already exists. Replace it with the current pattern?';

  @override
  String get filePatternDelete => 'Delete template';

  @override
  String filePatternDeleteConfirm(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get filePatternSaveFailed => 'Couldn’t save the template. Try again.';

  @override
  String get filePatternDeleteFailed =>
      'Couldn’t delete the template. Try again.';

  @override
  String get filePatternReadFailed => 'Couldn’t load saved templates';

  @override
  String get filePatternLimit =>
      'No more templates can be added. Delete or replace a saved template.';

  @override
  String get indexKeepResults => 'Review and clear saved results by feature';

  @override
  String get peopleTitle => 'People';

  @override
  String get peopleIntro => 'Group photos by face and add names.';

  @override
  String get peopleModelDownloadDetail =>
      'Face detection and grouping require about 10 MB of models.';

  @override
  String get peopleSettings => 'Find and group photos of the same person.';

  @override
  String get peoplePreparing => 'Preparing people albums';

  @override
  String get peopleStopping => 'Stopping face grouping';

  @override
  String get peopleStart => 'Enable face grouping';

  @override
  String get peopleClear => 'Clear face data';

  @override
  String get peopleConfirm => 'Clear face data?';

  @override
  String get peopleClearBody =>
      'Clearing face data turns off People and removes face features, groups and names. Photos and other albums are kept.';

  @override
  String get peopleFailure => 'Face grouping stopped. Try again.';

  @override
  String get peopleListFailure => 'Couldn’t load people.';

  @override
  String get peopleMissing => 'No faces found yet';

  @override
  String get personUnnamed => 'Unnamed';

  @override
  String get personName => 'Name';

  @override
  String get personEdit => 'Edit name';

  @override
  String get personNameHelp => 'Leave blank to remove the name';

  @override
  String get personNameFailure =>
      'Couldn’t save the name. Reopen People and try again.';

  @override
  String get personNoPhotos => 'No photos left in this album';

  @override
  String get personNoPhotosHint => 'Open People to see the other groups.';

  @override
  String get placeTitle => 'Places';

  @override
  String get placeSettings =>
      'Read location details from photos to show where they were taken on an offline map.';

  @override
  String get placeIntro =>
      'Group photos by GPS coordinates and browse the locations on an offline map.';

  @override
  String placeNear(String name) {
    return 'Near $name';
  }

  @override
  String get placeCoordinates => 'GPS coordinates';

  @override
  String get placeStart => 'Find places';

  @override
  String get placePreparing => 'Preparing to read locations';

  @override
  String get placeStopping => 'Stopping location indexing';

  @override
  String get placeClear => 'Clear places';

  @override
  String get placeConfirm => 'Clear saved locations?';

  @override
  String get placeClearBody =>
      'Location indexing will stop and saved locations will be cleared. Photo GPS data and saved filters are kept.';

  @override
  String get placeFailure => 'Couldn’t read photo locations. Try again.';

  @override
  String get placeMissing => 'No photos with GPS coordinates found';

  @override
  String get placeReset => 'Show the whole map';

  @override
  String get placeOverview => 'Places in the library';

  @override
  String get placeListFailure => 'Couldn’t load places';

  @override
  String get placeChoose =>
      'Choose a place to filter photos in the current view.';

  @override
  String get qualityTitle => 'Photo quality';

  @override
  String get qualitySettings =>
      'Check sharpness, exposure and resolution to compare similar photos.';

  @override
  String get qualityIntro =>
      'Check sharpness, exposure and resolution, then review photos by issue.';

  @override
  String get qualitySoft => 'Possibly blurry';

  @override
  String get qualityDark => 'Possibly underexposed';

  @override
  String get qualityBright => 'Possibly overexposed';

  @override
  String get qualitySmall => 'Low resolution';

  @override
  String get qualitySizeHint =>
      'Shorter side below 480 pixels or fewer than 500,000 pixels in total.';

  @override
  String get qualityStart => 'Start checking';

  @override
  String get qualityCheck => 'Preparing to check photo quality';

  @override
  String get qualityPause => 'Stopping the quality check';

  @override
  String qualityProgress(int count, int total) {
    return 'Checked $count of $total photos';
  }

  @override
  String get qualityFailure => 'The quality check was interrupted. Try again.';

  @override
  String get qualityErase => 'Clear results';

  @override
  String get qualityRemoval => 'Clear photo quality results?';

  @override
  String get qualityRemovalBody =>
      'Clearing results turns off quality checks. Run the checks again to use quality filters and suggestions.';

  @override
  String get qualityPickDetail => 'Suggested · Sharper detail';

  @override
  String get qualityPickExposure => 'Suggested · Better exposure';

  @override
  String get qualityPickResolution => 'Suggested · Higher resolution';

  @override
  String get ruleAlbumsEmpty => 'No rule albums yet';

  @override
  String get ruleAlbums => 'Rule albums';

  @override
  String get ruleSave => 'Save as rule album';

  @override
  String get ruleUpdate => 'Update album rules';

  @override
  String get ruleHint =>
      'New photos that match these conditions appear in the album automatically.';

  @override
  String get ruleSaved => 'Saved to Rule albums in Albums.';

  @override
  String get ruleReadFailed => 'Couldn’t load the rule album.';

  @override
  String get ruleSaveFailed => 'Couldn’t save the rule. Try again.';

  @override
  String get ruleDeleteFailed => 'Couldn’t delete the rule. Try again.';

  @override
  String get ruleDelete => 'Delete rule album?';

  @override
  String ruleDeleteDetails(String name) {
    return 'This removes the rule for “$name” and keeps the photos.';
  }

  @override
  String get ruleChanged => 'The rules changed. Reopen the album.';

  @override
  String get ruleNoSearch =>
      'Enable content search to match photos by description.';

  @override
  String get manageAnalysisResults => 'Manage analysis results';

  @override
  String get analysisResults => 'Analysis results';

  @override
  String get analysisReading => 'Loading results';

  @override
  String get analysisStopping => 'Stopping analysis';

  @override
  String get analysisPreparing => 'Preparing analysis';

  @override
  String get analysisClearing => 'Clearing results';

  @override
  String get analysisTaskFailed => 'Analysis stopped. See analysis results.';

  @override
  String get analysisEmpty => 'No results yet';

  @override
  String get analysisStored => 'Saved records available';

  @override
  String analysisChecked(int count) {
    return '$count photos checked';
  }

  @override
  String get analysisClear => 'Clear';

  @override
  String get analysisResultFailed => 'Analysis interrupted';

  @override
  String get settingsData => 'Data';

  @override
  String get modelTransferFailed =>
      'Couldn’t finish downloading or enabling the model. Try again.';

  @override
  String get cancelModelDownload => 'Cancel download';

  @override
  String get modelBackground => 'Download in background';

  @override
  String get applyingModel => 'Enabling the model';

  @override
  String get preparingModelDownload => 'Preparing download';

  @override
  String get downloadTextModel => 'Download text recognition models';

  @override
  String get downloadPeopleModel => 'Download models for People';

  @override
  String get downloadSearchModel => 'Download content search models';

  @override
  String get searchModelDetail =>
      'Search by description or image uses about 504 MB of models shared with smart albums.';

  @override
  String get viewModelProgress => 'View download progress';

  @override
  String get analysisSearchIndex => 'Content search';

  @override
  String get automaticExactHelp =>
      'Find identical files in the background. Turn this off to show each copy separately.';

  @override
  String get automaticSimilarHelp =>
      'Group similar photos for side-by-side comparison.';

  @override
  String get automaticSmartHelp =>
      'Group photos in the background by content and saved terms.';

  @override
  String get automaticContentHelp =>
      'Build a background index for searches by description or image and for description rules in albums.';

  @override
  String get clearExactConfirm => 'Clear duplicate results?';

  @override
  String get clearSimilarConfirm => 'Clear similar photo results?';

  @override
  String get clearSmartConfirm => 'Clear smart album classifications?';

  @override
  String get clearContentConfirm => 'Clear the content search index?';

  @override
  String get clearExactImpact =>
      'Duplicate detection and grouping will turn off. Photos, preferred copies and ignored groups are kept.';

  @override
  String get clearSimilarImpact =>
      'Similarity checks will stop. Photos, preferences, exclusions and ignored groups are kept.';

  @override
  String get clearSmartImpact =>
      'Background classification will stop. Terms, icons and manual changes are kept.';

  @override
  String get clearContentImpact =>
      'Background indexing will stop. Rebuild the index to search by description or image and match descriptions in rule albums.';

  @override
  String analysisDuplicateCount(int count) {
    return 'Duplicate groups: $count';
  }

  @override
  String analysisContentCount(int count) {
    return 'Index entries: $count';
  }

  @override
  String analysisSmartCount(int count) {
    return 'Classifications: $count';
  }

  @override
  String analysisSimilarCount(int count) {
    return 'Analysis results: $count';
  }

  @override
  String get qualityNone => 'No photos match the filter';

  @override
  String qualitySkipped(int count) {
    return 'Couldn’t check $count photos';
  }

  @override
  String get qualityNotStarted => 'No photo quality results yet';

  @override
  String get qualityRunning => 'Checking photo quality';

  @override
  String get analysisSettings => 'Features';

  @override
  String get photoTextSettingsHelp =>
      'Recognize text in images for searching and copying.';

  @override
  String get photoTextTitle => 'Text in images';

  @override
  String get photoTextAction => 'Extract text';

  @override
  String get photoTextHelp =>
      'Search and copy Chinese, English and Japanese text in images. Screenshots are processed first.';

  @override
  String get photoTextStart => 'Enable text recognition';

  @override
  String get textModelDownloadDetail =>
      'Text recognition for Chinese, English and Japanese requires about 21.5 MB of models.';

  @override
  String get photoTextNoResults => 'No text is available to search yet';

  @override
  String get photoTextPrompt => 'Find text in images';

  @override
  String filterImageText(String text) {
    return 'Image text · $text';
  }

  @override
  String get photoTextPrepare => 'Preparing text recognition';

  @override
  String modelDownloadPercent(int percent) {
    return 'Downloading models · $percent%';
  }

  @override
  String photoTextProgress(int count, int total) {
    return '$count of $total images indexed';
  }

  @override
  String photoTextSkipped(int count) {
    return 'Skipped $count images that could not be read.';
  }

  @override
  String get photoTextWaiting => 'Analysis will resume automatically when idle';

  @override
  String get photoTextFailure => 'Text recognition stopped. Try again.';

  @override
  String get photoTextStopping => 'Stopping text recognition';

  @override
  String get photoTextClear => 'Clear recognized text';

  @override
  String get photoTextRemoval => 'Clear recognized text?';

  @override
  String get photoTextRemovalBody =>
      'Clearing results stops background text recognition. Run recognition again to search for text in images.';

  @override
  String get photoTextNone => 'No text recognized.';

  @override
  String get photoTextUnavailable => 'Couldn’t read the text. Try again.';

  @override
  String get photoTextSelect =>
      'Drag to select characters or click to select a line.';

  @override
  String get photoTextCopyAll => 'Copy all text';

  @override
  String get photoTextCopySelection => 'Copy selection';

  @override
  String get photoTextCopied => 'Text copied';

  @override
  String get photoTextCopyFailed => 'Couldn’t copy the text. Try again.';

  @override
  String get photoTextRead => 'Recognizing text';

  @override
  String get photoTextFind => 'Search';

  @override
  String get photoTextModelNeeded =>
      'Extracting text from an image requires about 21.5 MB of models.';

  @override
  String get photoTextLimit => 'Enter a single line with up to 128 characters.';

  @override
  String get fileTemplateCustom => 'Custom folders';

  @override
  String get fileTemplatePath => 'Folder pattern';

  @override
  String get fileTemplateName => 'File name pattern';

  @override
  String get fileTemplateInsert => 'Insert field';

  @override
  String get fileTemplateYear => 'Year';

  @override
  String get fileTemplateMonth => 'Month';

  @override
  String get fileTemplateDay => 'Day';

  @override
  String get fileTemplateOriginal => 'Original name';

  @override
  String get fileTemplateCounter => 'Sequence';

  @override
  String get fileTemplateSource => 'Source folder';

  @override
  String get fileTemplateCategory => 'Category';

  @override
  String get fileTemplateNameHelp =>
      'Use [name] for the original name, [NNN] for numbers or [abc] and [ABC] for letters. Extensions are kept.';

  @override
  String get fileTemplatePathHelp =>
      'Separate up to 8 folder levels with /. Dates follow the library date.';

  @override
  String get fileTemplateConflict =>
      'Conflicting file names get a number at the end.';

  @override
  String get fileTemplateInvalid =>
      'Check the fields and remove any characters Windows disallows in names.';

  @override
  String get fileTemplateMissing =>
      'Some photos lack a required date, album or category. Adjust the pattern.';

  @override
  String get fileTemplateChanged =>
      'A filename or path changed. Check the updated preview.';

  @override
  String get fileTemplateNeedsName =>
      'Include [name] or a sequence such as [NNN].';

  @override
  String get filePartsAdd => 'Add field';

  @override
  String get filePartsLower => 'Letters (a, b, c)';

  @override
  String get filePartsUpper => 'Letters (A, B, C)';

  @override
  String get filePartsLetters => 'Letters';

  @override
  String get filePartsSequence => 'Numbers';

  @override
  String get filePartsPresets => 'Templates';

  @override
  String get filePartsEdit => 'Edit template';

  @override
  String get filePartsCompose => 'Use fields';

  @override
  String get filePartsText => 'Custom text';

  @override
  String get filePartsTextEdit => 'Edit text';

  @override
  String get filePartsHint =>
      'Select a field to replace or move it. Select a symbol to change the separator.';

  @override
  String get filePartsLevelHint =>
      'Select a symbol between fields to start a subfolder or join names.';

  @override
  String get filePartsBefore => 'Move earlier';

  @override
  String get filePartsAfter => 'Move later';

  @override
  String get filePartsRemove => 'Remove';

  @override
  String get filePartsSeparator => 'Separator';

  @override
  String get filePartsNone => 'None';

  @override
  String get filePartsSpace => 'Space';

  @override
  String get filePartsUnderscore => 'Underscore';

  @override
  String get filePartsDash => 'Hyphen';

  @override
  String get filePartsPeriod => 'Period';

  @override
  String get filePartsNext => 'Subfolder';

  @override
  String get filePartsOriginal => 'Original name';

  @override
  String get filePartsResult => 'New name';

  @override
  String get filePartsPath => 'Destination preview';

  @override
  String get filePartsNeedsName => 'Add the original name or a number.';

  @override
  String get filePartsInvalid =>
      'Check the text and separators for characters not allowed in a file name.';

  @override
  String get filePartsNumber => 'Number of digits';

  @override
  String get filePartsCustom => 'Custom';

  @override
  String get filePartsDepth => 'Use up to eight folder levels.';

  @override
  String get filePartsEmpty => 'Add text, a date or another field';

  @override
  String get onThisDay => 'On this day';

  @override
  String get memorySettingsHelp =>
      'Choose which photos to skip when looking back at this day in earlier years';

  @override
  String get memoryManage => 'Manage';

  @override
  String get memorySkipScreenshots => 'Skip screenshots';

  @override
  String get memorySkipFolders => 'Folders to skip';

  @override
  String get memoryHidePhoto => 'Hide this photo from On this day';

  @override
  String get memoryUnhide => 'Show hidden photos again';

  @override
  String get memoryEmpty => 'No photos from this day in previous years';

  @override
  String memoryYearsAgo(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years years ago today',
      one: 'One year ago today',
    );
    return '$_temp0';
  }

  @override
  String get memoryLookBack => 'Look back';

  @override
  String get memoryViewYear => 'View all';

  @override
  String get slideshow => 'Slideshow';

  @override
  String get slideshowPlay => 'Play';

  @override
  String get slideshowShuffle => 'Shuffle';

  @override
  String get slideshowStop => 'Stop slideshow';

  @override
  String get slideshowInterval => 'Time per photo';

  @override
  String slideshowSeconds(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds seconds',
      one: '1 second',
    );
    return '$_temp0';
  }

  @override
  String get diagnosticsTitle => 'Diagnostics';

  @override
  String get diagnosticsHelp => 'Save runtime information for troubleshooting';

  @override
  String get diagnosticsExport => 'Export';

  @override
  String get diagnosticsExportAction => 'Export diagnostics';

  @override
  String get diagnosticsFileType => 'Diagnostic archive';

  @override
  String get diagnosticsCollecting => 'Exporting diagnostics';

  @override
  String get diagnosticsSaved => 'Diagnostics saved';

  @override
  String get diagnosticsFailed => 'Could not export diagnostics';

  @override
  String get diagnosticsChooseAgain => 'Choose location';

  @override
  String get diagnosticsOpenFailed => 'Could not open the saved location';

  @override
  String get diagnosticsCancelled => 'Export cancelled';

  @override
  String get updateSettings => 'Update settings';

  @override
  String get updatePolicy => 'Automatic updates';

  @override
  String get updateChannel => 'Update channel';

  @override
  String get updateManual => 'Check manually';

  @override
  String get updateCheckAutomatically => 'Check automatically';

  @override
  String get updateDownloadAutomatically => 'Download automatically';

  @override
  String get updateStable => 'Stable';

  @override
  String get updatePreview => 'Preview';

  @override
  String get updateCheck => 'Check for updates';

  @override
  String get updateView => 'View update';

  @override
  String get updateRestart => 'Restart and update';

  @override
  String get updateTitle => 'Update Ame';

  @override
  String get updateAvailable => 'An update is available';

  @override
  String get updateCurrent => 'Ame is up to date';

  @override
  String get updateChecking => 'Checking for updates';

  @override
  String get updateDownloading => 'Downloading update';

  @override
  String get updateVerifying => 'Verifying update';

  @override
  String get updateStopping => 'Stopping download';

  @override
  String get updateReady => 'Update ready';

  @override
  String get updateRestarting => 'Restarting Ame';

  @override
  String get updateDownload => 'Download update';

  @override
  String get updateLater => 'Later';

  @override
  String get updateStop => 'Stop download';

  @override
  String get updateReadyHelp => 'Restart Ame to install the update.';

  @override
  String get updateUnavailable =>
      'Use an installed or portable release to check for updates.';

  @override
  String get updateOpenStore => 'Open Microsoft Store';

  @override
  String get updateStoreManaged => 'Updates are managed by Microsoft Store.';

  @override
  String get updateStoreOpenFailure =>
      'Could not open Microsoft Store. Try again later.';

  @override
  String get updateNetworkFailure =>
      'Could not check for or download updates. Try again later.';

  @override
  String get updateReleaseFailure =>
      'Update information is incomplete. Try again later.';

  @override
  String get updatePackageFailure =>
      'The update package is incomplete. Download it again.';

  @override
  String get updateStorageFailure =>
      'Could not save the update. Check available space and folder permissions.';

  @override
  String get updateInstallationFailure =>
      'The update could not be installed. You can keep using the current version.';

  @override
  String get updateShutdownFailure =>
      'An operation could not finish. Try again later.';

  @override
  String get updateInstalled => 'Ame has been updated';

  @override
  String get updateCancelled => 'Update installation cancelled';

  @override
  String get updateFailed => 'Update failed';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsPersonalization => 'Personalization';

  @override
  String get settingsLanguage => 'App language';

  @override
  String get settingsLanguageHelp => 'Choose the language used in Ame.';

  @override
  String get languageSystem => 'Follow system';

  @override
  String get languageChinese => '简体中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageJapanese => '日本語';

  @override
  String get settingsTheme => 'App theme';

  @override
  String get settingsThemeHelp =>
      'Choose a light or dark appearance. The accent color follows Windows.';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get settingsBrowsing => 'Browsing';

  @override
  String get settingsWheel => 'Mouse wheel';

  @override
  String get settingsWheelHelp =>
      'Choose what scrolling does when viewing a photo.';

  @override
  String get settingsWheelZoom => 'Zoom in or out';

  @override
  String get settingsWheelNavigate => 'Go to the previous or next photo';

  @override
  String get settingsOpenPhoto => 'Opening photos';

  @override
  String get settingsOpenPhotoHelp =>
      'Automatic fits large photos to the window and shows smaller photos at actual size.';

  @override
  String get viewerAutomatic => 'Automatic';

  @override
  String get viewerFitWindow => 'Fit to window';

  @override
  String get viewerActualSize => 'Actual size';

  @override
  String get settingsThumbnailSpeed => 'Thumbnail loading speed';

  @override
  String get settingsThumbnailSpeedHelp =>
      'Higher speeds load more thumbnails at once and use more resources.';

  @override
  String get sizeSmall => 'Small';

  @override
  String get sizeMedium => 'Medium';

  @override
  String get sizeLarge => 'Large';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsVersion => 'Version';

  @override
  String get settingsLicenses => 'Open-source notices';

  @override
  String get settingsLicensesHelp =>
      'View the open-source software and licenses used by Ame.';

  @override
  String get settingsSaveFailed => 'Couldn\'t save settings';

  @override
  String get startupFailureTitle => 'Cedarflake Ame couldn\'t start';

  @override
  String get copyDiagnostics => 'Copy diagnostics';

  @override
  String get diagnosticsCopied => 'Diagnostics copied';

  @override
  String get startupUnsupportedCatalog =>
      'This version of Ame does not support this library\'s data format. Export the diagnostics for troubleshooting.';

  @override
  String get startupDatabaseError =>
      'Ame couldn\'t read the library. Check that the drive is available, then restart Ame. If it still won\'t open, export the diagnostics.';

  @override
  String get startupCatalogError =>
      'Restart Ame to try opening the library again. If it still won\'t open, export the diagnostics.';

  @override
  String get startupComponentError =>
      'An app component couldn\'t load. Restart Ame. If it still won\'t start, export the diagnostics.';

  @override
  String get choose => 'Choose';

  @override
  String get notSet => 'Not set';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsEmpty => 'No notifications';

  @override
  String get notificationHistory => 'History';

  @override
  String get acknowledge => 'Got it';

  @override
  String get notificationDetails => 'Notification details';

  @override
  String get sourceDirectory => 'Folder';

  @override
  String get technicalCode => 'Technical code';

  @override
  String get close => 'Close';

  @override
  String get operationFailedDetails =>
      'The operation didn\'t finish. Details are available.';

  @override
  String get retry => 'Retry';

  @override
  String get errorCode => 'Error code';

  @override
  String get openLocation => 'Open location';

  @override
  String get openLocationFailed => 'Couldn\'t open this location. Try again.';

  @override
  String get loading => 'Loading';

  @override
  String elapsedTime(String duration) {
    return 'Running for $duration';
  }

  @override
  String get occurredAt => 'Time';

  @override
  String elapsedSeconds(int seconds) {
    return '$seconds s';
  }

  @override
  String elapsedMinutes(int minutes, int seconds) {
    return '$minutes min $seconds s';
  }

  @override
  String elapsedHours(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String get notificationsUnread => 'Notifications, unread messages';

  @override
  String get notificationsRead => 'Notifications, no unread messages';

  @override
  String get windowMinimize => 'Minimize';

  @override
  String get windowRestore => 'Restore';

  @override
  String get windowMaximize => 'Maximize';

  @override
  String get chooseFolder => 'Choose folder';

  @override
  String get albumCreated => 'Album created';

  @override
  String get albumRenamed => 'Album renamed';

  @override
  String get albumIconChanged => 'Album icon changed';

  @override
  String get albumDeleted => 'Album deleted';

  @override
  String get removedFromAlbum => 'Removed from album';

  @override
  String movedToAlbum(String name) {
    return 'Moved to “$name”';
  }

  @override
  String addedToAlbum(String name) {
    return 'Added to “$name”';
  }

  @override
  String get archiveExported => 'Organization records exported';

  @override
  String get backupSaved => 'Backup saved to the selected location.';

  @override
  String get archiveRestored => 'Organization records restored';

  @override
  String get unlinkedRecordsKept => 'Unlinked records were kept.';

  @override
  String get favoriteAdded => 'Added to favorites';

  @override
  String get favoriteRemoved => 'Removed from favorites';

  @override
  String get unlinkedRecordsCleared => 'Unlinked records cleared';

  @override
  String recordsCleared(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cleared $countString records.',
      one: 'Cleared $countString record.',
    );
    return '$_temp0 Your photos and albums were kept.';
  }

  @override
  String get changesSaveFailed => 'Couldn\'t save changes';

  @override
  String get organizationRecordChanged =>
      'The photo or its organization record changed. The current record was kept.';

  @override
  String get organizationHistoryChanged =>
      'The action history changed. Reopen the menu.';

  @override
  String get organizationSelectionChanged =>
      'The photo or its organization details changed. Try again.';

  @override
  String get organizationSelectionExpired =>
      'The photo or its organization details changed. Select the photos again.';

  @override
  String get changesUnconfirmed =>
      'Couldn\'t confirm that the changes were saved. Try again.';

  @override
  String get undoCompleted => 'Undone';

  @override
  String get redoCompleted => 'Redone';

  @override
  String get undoFailed => 'Couldn\'t undo';

  @override
  String get redoFailed => 'Couldn\'t redo';

  @override
  String get undo => 'Undo';

  @override
  String get changesSaved => 'Changes saved';

  @override
  String get libraryRefreshPending =>
      'The library hasn\'t refreshed yet. Try again.';

  @override
  String get locationRefreshFailed =>
      'Couldn\'t refresh library locations. Try again.';

  @override
  String get displayRefreshSuperseded =>
      'The library was saved. Another operation interrupted the display update. Refresh the view again.';

  @override
  String get deferredOrganization => 'Moved to Organize later';

  @override
  String get ignored => 'Ignored';

  @override
  String get restoredToInbox => 'Returned to “To organize”';

  @override
  String get relocationUnsupported =>
      'The current scan service doesn\'t support relocating this library.';

  @override
  String get albumRemovalRemaining =>
      'Album details changed. Retry the remaining items.';

  @override
  String albumRemovalFailed(String name) {
    return 'Couldn\'t delete “$name”. Try again.';
  }

  @override
  String get operationStopped => 'The operation stopped.';

  @override
  String get operationIncomplete =>
      'Couldn\'t finish the operation. Try again.';

  @override
  String get folderStillUpdating =>
      'The folder changed or is still updating. Try again later.';

  @override
  String get folderRemovedRefreshPending =>
      'The folder was removed. Close this window, then refresh the library.';

  @override
  String get folderRemovalFailed => 'Couldn\'t remove the folder. Try again.';

  @override
  String get scanEndedWithoutResult =>
      'The library update ended without a result.';

  @override
  String get updatePausedRestart =>
      'The library update paused. Start the update again.';

  @override
  String get sourceChangedDuringUpdate =>
      'Source files changed during the update. Try again.';

  @override
  String get updateSourceChanged => 'The sources changed. Select them again.';

  @override
  String get addToAlbum => 'Add to album';

  @override
  String get moveToAnotherAlbum => 'Move to another album';

  @override
  String get addOrMoveToAlbum => 'Add or move to album';

  @override
  String filterFormat(String format) {
    return 'Format: $format';
  }

  @override
  String filterWidth(String range) {
    return 'Width: $range px';
  }

  @override
  String filterHeight(String range) {
    return 'Height: $range px';
  }

  @override
  String filterCamera(String camera) {
    return 'Camera: $camera';
  }

  @override
  String filterFileSize(String range, String unit) {
    return 'File size: $range $unit';
  }

  @override
  String get organizationEnterFailed =>
      'Couldn\'t enter organization mode. Try again.';

  @override
  String get galleryReturnFailed =>
      'Couldn\'t return to the library. Try again.';

  @override
  String get organizationScopeFailed =>
      'Couldn\'t switch the organization scope. Try again.';

  @override
  String get conflictOpenFailed =>
      'Couldn\'t open the photos with conflicting albums. Try again.';

  @override
  String get organizationPositionUnsaved =>
      'Your place hasn\'t been saved. Try again.';

  @override
  String get organizationPositionUnreadable =>
      'Couldn\'t read your saved place. Try again.';

  @override
  String get organizationResumeFailed =>
      'Couldn\'t resume where you left off. Try again.';

  @override
  String get organizationNextFailed =>
      'Your changes were saved. Try opening the next photo again.';

  @override
  String get organizationLibraryUpdating =>
      'The library is updating. Try switching photos again.';

  @override
  String get organizationViewChanged =>
      'This view changed. Try switching photos again.';

  @override
  String get unknown => 'Unknown';

  @override
  String get smartAnalysisInterrupted => 'Smart album analysis was interrupted';

  @override
  String get smartResultsAvailable => 'You can still browse existing results.';

  @override
  String get albumConflict => 'Conflicting albums';

  @override
  String conflictsDeferred(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$countString groups need albums. They were moved to Organize later.',
      one: '$countString group needs an album. It was moved to Organize later.',
    );
    return '$_temp0';
  }

  @override
  String get viewAction => 'View';

  @override
  String get duplicatePhotos => 'Duplicate photos';

  @override
  String get similarPhotos => 'Similar photos';

  @override
  String get openInExplorer => 'Open in File Explorer';

  @override
  String get openInExplorerFailed => 'Couldn\'t open File Explorer';

  @override
  String get stopping => 'Stopping';

  @override
  String get duplicateRunning => 'Looking for duplicates';

  @override
  String get duplicateIncomplete => 'Duplicate search didn\'t finish';

  @override
  String get waitingForBackground => 'Waiting for background work';

  @override
  String get paused => 'Paused';

  @override
  String get duplicateEmptyAfter => 'No duplicates found in the photos checked';

  @override
  String get duplicateWaitResults => 'Duplicate photos will appear here.';

  @override
  String get duplicateLocationsChanged =>
      'Some photos in this group have changed location';

  @override
  String get resultsUnavailable => 'Couldn\'t load results';

  @override
  String get viewDuplicates => 'View duplicate photos';

  @override
  String get backToDuplicates => 'Back to duplicate photos';

  @override
  String get duplicateGroups => 'Duplicate groups';

  @override
  String get ignoredGroupsEmpty => 'No ignored groups';

  @override
  String get similarGroups => 'Similar groups';

  @override
  String get similarityLevel => 'Similarity';

  @override
  String get similarityStrict => 'Strict';

  @override
  String get similarityStandard => 'Standard';

  @override
  String get similarityBroad => 'Broad';

  @override
  String get viewSimilar => 'View similar photos';

  @override
  String get similarEmpty => 'No similar groups found in the photos checked';

  @override
  String get similarWaitResults => 'Similar photos will appear here';

  @override
  String get comparePhotos => 'Compare photos';

  @override
  String get chooseComparison => 'Choose photos to compare';

  @override
  String get syncComparison => 'Sync zoom and pan';

  @override
  String get resetComparison => 'Reset comparison view';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get setPreferred => 'Set as preferred';

  @override
  String get selectPhoto => 'Select photo';

  @override
  String get deselectPhoto => 'Deselect photo';

  @override
  String get clearPreferred => 'Clear preference';

  @override
  String get ignoreGroup => 'Ignore group';

  @override
  String get restoreGroup => 'Restore group';

  @override
  String get selectionSaveFailed => 'Couldn\'t save your selection. Try again.';

  @override
  String groupCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString groups',
      one: '$countString group',
    );
    return '$_temp0';
  }

  @override
  String photoCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString photos',
      one: '$countString photo',
    );
    return '$_temp0';
  }

  @override
  String deselectNamedGroup(String name) {
    return 'Deselect photo group: $name';
  }

  @override
  String selectNamedGroup(String name) {
    return 'Select photo group: $name';
  }

  @override
  String get filter => 'Filter';

  @override
  String get showSubfolders => 'Show subfolders';

  @override
  String get hideSubfolders => 'Hide subfolders';

  @override
  String get allPhotosFilter => 'All photos';

  @override
  String locationCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString locations',
      one: '$countString location',
    );
    return '$_temp0';
  }

  @override
  String duplicatePhotoCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString duplicate photos',
      one: '$countString duplicate photo',
    );
    return '$_temp0';
  }

  @override
  String physicalFileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files',
      one: '$countString file',
    );
    return '$_temp0';
  }

  @override
  String get cloudOnly => 'Cloud only';

  @override
  String get folderOffline => 'Folder offline';

  @override
  String get temporarilyInaccessible => 'Temporarily unavailable';

  @override
  String get deleteChangedFile =>
      'The file changed and was kept. Review the latest photo, then select it again to confirm.';

  @override
  String get noPhotosToDelete => 'No photos to delete';

  @override
  String aboutToDeletePhotos(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'About to delete $countString photos',
      one: 'About to delete $countString photo',
    );
    return '$_temp0';
  }

  @override
  String confirmDeleteFiles(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $countString files?',
      one: 'Delete $countString file?',
    );
    return '$_temp0';
  }

  @override
  String confirmDeleteWholeGroup(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete all $countString files in this group?',
      one: 'Delete the only file in this group?',
    );
    return '$_temp0';
  }

  @override
  String confirmDeleteGroups(int groups, int files) {
    final intl.NumberFormat groupsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String groupsString = groupsNumberFormat.format(groups);
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);

    String _temp0 = intl.Intl.pluralLogic(
      groups,
      locale: localeName,
      other: '$groupsString photo groups',
      one: '$groupsString photo group',
    );
    String _temp1 = intl.Intl.pluralLogic(
      files,
      locale: localeName,
      other: '$filesString files',
      one: '$filesString file',
    );
    return 'Delete $_temp0 containing $_temp1?';
  }

  @override
  String get destinationFolderDirect => 'Directly in the destination folder';

  @override
  String get byCategory => 'By category';

  @override
  String get byAlbum => 'By album';

  @override
  String get byDate => 'By date';

  @override
  String get bySourceFolder => 'By source folder';

  @override
  String get byAlbumYear => 'By album and year';

  @override
  String get dateFolderRule =>
      'Create YYYY-MM folders using library dates. Files without dates are skipped.';

  @override
  String get albumYearRule =>
      'Use album and year folders based on library dates, for example Travel/2024.';

  @override
  String get unknownDestinationRule =>
      'Files without a destination are skipped. A report is saved in the destination folder.';

  @override
  String get copy => 'Copy';

  @override
  String get move => 'Move';

  @override
  String get rename => 'Rename';

  @override
  String get deleteAction => 'Delete';

  @override
  String filesCompleted(String action, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files',
      one: '$countString file',
    );
    return '$action: $_temp0';
  }

  @override
  String get deleted => 'Deleted';

  @override
  String get completed => 'Completed';

  @override
  String filesIncomplete(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Incomplete: $countString';
  }

  @override
  String filesStopped(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Stopped: $countString';
  }

  @override
  String filesSkipped(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Skipped: $countString';
  }

  @override
  String get noFilesProcessed => 'No files were processed.';

  @override
  String get reportNotNeeded => 'No report needed';

  @override
  String get reportSaved => 'Report saved';

  @override
  String get reportFailed => 'Couldn\'t create the report';

  @override
  String get checkFileOperation => 'Check file operation';

  @override
  String get generateReport => 'Create report';

  @override
  String preparingOperation(String action) {
    return 'Preparing: $action';
  }

  @override
  String runningOperation(String action) {
    return 'In progress: $action';
  }

  @override
  String operationEnded(String action) {
    return 'Finished: $action';
  }

  @override
  String operationStoppedLabel(String action) {
    return 'Stopped: $action';
  }

  @override
  String get fileOperationNeedsAttention => 'File operation needs attention';

  @override
  String get notStarted => 'Not started';

  @override
  String get verifyResults => 'Results need checking';

  @override
  String get moveIncomplete => 'Move incomplete';

  @override
  String get filesProcessedRefreshPending =>
      'Files processed, library update pending';

  @override
  String get incomplete => 'Incomplete';

  @override
  String get stopped => 'Stopped';

  @override
  String get resultsToVerify => 'Results awaiting review';

  @override
  String get photoCopiesPending =>
      'Ame is checking for other copies of the selected photos. Try again shortly.';

  @override
  String get duplicateVerificationPending =>
      'Ame is checking the photos in these groups. Try again shortly.';

  @override
  String get selectedPhotosChanged =>
      'The selected photos changed. Review the library and select them again.';

  @override
  String get selectedFilesChanged =>
      'The selected files changed. Review them and select them again.';

  @override
  String get deleteFilesUnverified =>
      'The files changed or couldn\'t be verified. Review the latest photos and select them again to confirm deletion.';

  @override
  String get filesUnverified =>
      'The files changed or couldn\'t be verified. Review the latest files and select them again.';

  @override
  String get multipleFileLocations =>
      'These photos have multiple file locations. Clear the selection, then use each photo\'s context menu.';

  @override
  String get destinationMatchesSource =>
      'This destination matches the original file. Choose another folder or name.';

  @override
  String get destinationUnavailable =>
      'Couldn\'t open the destination folder. Choose it again.';

  @override
  String get selectedFilesUnreadable =>
      'Couldn\'t read the selected files. Refresh the library and select them again.';

  @override
  String get retainedPhotoChanged =>
      'The photo to keep changed or couldn\'t be read. Select the photo to keep again. No files were deleted.';

  @override
  String get fileNameUnavailable =>
      'This file name isn\'t available. Choose another name.';

  @override
  String get fileOperationPrepareFailed =>
      'Couldn\'t prepare the file operation. Select the files and try again.';

  @override
  String get fileOperationBusy =>
      'Another file operation is running. Try again later.';

  @override
  String get fileHistoryCheckRequired =>
      'Check the result in file operation history before continuing.';

  @override
  String get fileOperationCancelled => 'This operation was canceled.';

  @override
  String get fileReportTitle => 'Ame file organization report';

  @override
  String get fileReportTime => 'Operation time: ';

  @override
  String get fileReportFolder => 'Destination folder: ';

  @override
  String get fileReportSelected => 'Files selected: ';

  @override
  String get fileReportIntro =>
      'Only renamed, skipped, failed or unfinished items are listed.';

  @override
  String get fileReportSource => 'Source: ';

  @override
  String get fileReportResult => 'Result: ';

  @override
  String get fileReportSkipped => 'Skipped';

  @override
  String get fileReportReason => 'Reason: ';

  @override
  String get fileReportNotStarted =>
      'Files not processed because preparation was incomplete: ';

  @override
  String get fileReportRenamed =>
      'Saved with a number because the name was already in use';

  @override
  String get fileReportFailed => 'The file operation failed';

  @override
  String get fileReportCancelled => 'The operation was stopped';

  @override
  String get fileReportPending =>
      'File operation complete. Library update pending.';

  @override
  String get fileReportCopied => 'Copied, but the move is incomplete';

  @override
  String get fileReportUnknown =>
      'Check the operation history to confirm the result';

  @override
  String get fileReportActual => 'Saved to: ';

  @override
  String get fileReportPlanned => 'Planned destination: ';

  @override
  String get fileReportDetails => 'Details: ';

  @override
  String get fileReportMissingDate => 'No library date is available';

  @override
  String get fileReportAlbumPending =>
      'Album membership is still being updated';

  @override
  String get fileReportMissingAlbum => 'No album is available';

  @override
  String get fileReportMultipleAlbums =>
      'Multiple albums match. No destination was chosen.';

  @override
  String get fileReportMissingCategory => 'No image category is available';

  @override
  String get fileReportMissingFolder => 'No source folder name is available';

  @override
  String get fileReportUnavailable =>
      'The source file is unavailable. It may have been removed, be in use or need downloading.';

  @override
  String get fileReportChanged =>
      'The source file has changed. Select it again.';

  @override
  String get fileReportSameTarget => 'The file is already at the destination';

  @override
  String get fileReportInvalidName =>
      'The destination name is not valid on Windows';

  @override
  String get fileReportInvalidFolder =>
      'The destination folder is unavailable or cannot be written to';

  @override
  String get reportWriteFailed =>
      'The operation result was kept. You can create the report again from history.';

  @override
  String get fileProcessingUncertain =>
      'Some files may still need attention. Check file operation history.';

  @override
  String get moreFilters => 'More filters';

  @override
  String get filterPhotos => 'Filter photos';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get cancel => 'Cancel';

  @override
  String get apply => 'Apply';

  @override
  String get date => 'Date';

  @override
  String get dateField => 'Date type';

  @override
  String get startDate => 'Start date';

  @override
  String get endDate => 'End date';

  @override
  String get fileFormat => 'File format';

  @override
  String get fileSize => 'File size';

  @override
  String get width => 'Width';

  @override
  String get height => 'Height';

  @override
  String get minimum => 'Minimum';

  @override
  String get maximum => 'Maximum';

  @override
  String get unit => 'Unit';

  @override
  String get dimensions => 'Image dimensions';

  @override
  String get minimumWidth => 'Minimum width';

  @override
  String get maximumWidth => 'Maximum width';

  @override
  String get minimumHeight => 'Minimum height';

  @override
  String get maximumHeight => 'Maximum height';

  @override
  String get cameraInformation => 'Camera information';

  @override
  String get cameraHint => 'Make or model';

  @override
  String get invalidExtension =>
      'Choose up to 16 formats. Use up to 16 letters or digits per format.';

  @override
  String get invalidNumber => 'Enter zero or a positive number.';

  @override
  String get invalidInteger => 'Enter zero or a positive whole number.';

  @override
  String get fractionalBytes =>
      'The converted size must be a whole number of bytes.';

  @override
  String get numberTooLarge => 'This number is too large.';

  @override
  String get reversedRange => 'The maximum must be at least the minimum.';

  @override
  String get invalidDate => 'Enter a valid date, such as 2026-01-31.';

  @override
  String get reversedDates =>
      'The end date must be on or after the start date.';

  @override
  String get invalidCamera => 'Enter a make or model of up to 128 characters.';

  @override
  String get captureDate => 'Date taken';

  @override
  String get createdDate => 'Date created';

  @override
  String get modifiedDate => 'Date modified';

  @override
  String get favorites => 'Favorites';

  @override
  String get albums => 'Albums';

  @override
  String get smartAlbums => 'Smart albums';

  @override
  String get modelDownloading => 'Downloading the image analysis model';

  @override
  String get modelVerifying => 'Checking the model';

  @override
  String get modelEnabling => 'Enabling the image analysis model';

  @override
  String get modelEnabled => 'The image analysis model is ready';

  @override
  String get modelEnableCancelled => 'Model setup canceled';

  @override
  String get modelEnableFailed => 'Couldn\'t enable the image analysis model';

  @override
  String get modelPreparing => 'Preparing the image analysis model';

  @override
  String get modelConfigUnreadable =>
      'Couldn\'t read the model settings. Try again.';

  @override
  String get modelDownloadRetained =>
      'Download progress saved. Try again to resume.';

  @override
  String get modelEnableRetry =>
      'Try again. Ame will reuse the model files it has already downloaded.';

  @override
  String get albumNameInvalid =>
      'Enter an album name between 1 and 128 characters.';

  @override
  String get albumNameTaken =>
      'An album already has this name. Choose another name.';

  @override
  String get albumMissing =>
      'This album no longer exists. Choose another album.';

  @override
  String get organizationDataChanged =>
      'The photo or album details changed. Review them and try again.';

  @override
  String get organizationPositionChanged =>
      'Your place changed. Reopen this photo.';

  @override
  String get organizationReselectPhotos =>
      'The photo or its organization details changed. Cancel and select the photos again.';

  @override
  String get noActionablePhotos =>
      'No photos are available for this action. Select the photos again.';

  @override
  String get previousOperationRunning =>
      'The previous operation is still running. Try again later.';

  @override
  String get chooseConflictAlbum =>
      'This photo has conflicting albums. Choose one album.';

  @override
  String get photoInformationUpdating =>
      'Photo details are updating. Try again later.';

  @override
  String get saveResultUnknown => 'Couldn\'t confirm the save. Try again.';

  @override
  String get stoppingCurrentTask => 'Stopping the current task';

  @override
  String get resumeOrCancelPaused => 'Resume or cancel the paused task first';

  @override
  String get loadingLibrary => 'Loading library…';

  @override
  String get selectingFolder => 'Choosing folder…';

  @override
  String checkingFolderPhotos(String name) {
    return 'Checking photos in “$name”…';
  }

  @override
  String updatingFolder(String name) {
    return 'Updating “$name”…';
  }

  @override
  String addingFolder(String name) {
    return 'Adding “$name”…';
  }

  @override
  String get pausingEllipsis => 'Pausing…';

  @override
  String get stoppingEllipsis => 'Stopping…';

  @override
  String get loadingPhotos => 'Loading photos…';

  @override
  String get updateLibraryCancelled => 'Library update canceled';

  @override
  String get addFolderCancelled => 'Adding folder canceled';

  @override
  String get updateLibraryPaused => 'Library update paused';

  @override
  String get addFolderPaused => 'Adding folder paused';

  @override
  String get filesChangedRetry => 'Files changed. Try again.';

  @override
  String get updateLibraryFailed => 'Couldn\'t update the library';

  @override
  String get addFolderFailed => 'Couldn\'t add folder';

  @override
  String get updateComplete => 'Update complete';

  @override
  String get addComplete => 'Folder added';

  @override
  String totalPhotos(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString photos in total',
      one: '$countString photo in total',
    );
    return '$_temp0';
  }

  @override
  String photosAdded(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $countString photos',
      one: 'Added $countString photo',
    );
    return '$_temp0';
  }

  @override
  String photosValidated(int checked, int total, int files) {
    final intl.NumberFormat checkedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String checkedString = checkedNumberFormat.format(checked);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);

    return 'Photos checked: $checkedString/$totalString · Files checked: $filesString';
  }

  @override
  String filesCheckedPhotosFound(int files, int photos) {
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);
    final intl.NumberFormat photosNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String photosString = photosNumberFormat.format(photos);

    return 'Files checked: $filesString · Photos found: $photosString';
  }

  @override
  String get chooseFolderAgain => 'Choose folder again';

  @override
  String get retryRemoval => 'Retry removal';

  @override
  String get photos => 'Photos';

  @override
  String get removeFromLater => 'Remove from Organize later';

  @override
  String get organizeLater => 'Organize later';

  @override
  String get moveToPending => 'Back to “To organize”';

  @override
  String get markedNoOrganizationNeeded => 'Marked as “No action needed”';

  @override
  String get noOrganizationNeeded => 'No action needed';

  @override
  String get photoAnalysisPaused => 'Photo analysis interrupted';

  @override
  String get searchUnavailable => 'Search is temporarily unavailable';

  @override
  String get retryAnalysis => 'Retry analysis';

  @override
  String get searchContent => 'Image content';

  @override
  String get searchNamePath => 'File name and path';

  @override
  String get searchCurrentScope => 'Current view';

  @override
  String get searchEntireLibrary => 'Entire library';

  @override
  String get findRelatedPhotos => 'Find related photos';

  @override
  String get updateSearchResults => 'Update search results';

  @override
  String get retrySearch => 'Retry search';

  @override
  String get contentSearchHint => 'Describe the photos you want to find';

  @override
  String get fileSearchHint => 'Search file names or paths';

  @override
  String get contentSearchEmptyHint =>
      'Try another description, adjust the filters, or search the entire library.';

  @override
  String get filterSearchEmptyHint => 'Adjust or clear the filters.';

  @override
  String get searchNeedsModel =>
      'Check that Content search is on in Settings → Features.';

  @override
  String get searchDescriptionTooLong =>
      'Enter a description of up to 512 characters.';

  @override
  String get searchPartialAnalysis =>
      'Some photos haven\'t been analyzed. Available results were kept. Retry analysis.';

  @override
  String get searchLibraryChanged =>
      'The library just changed. Run the search again.';

  @override
  String get searchPhotoChanged =>
      'This photo changed or couldn\'t be read. Select it again.';

  @override
  String get searchAnalysisUnavailable =>
      'Photo analysis is unavailable. Try searching again.';

  @override
  String get searchIndexDamaged =>
      'Search data is damaged. Try again to rebuild it.';

  @override
  String get searchStorageUnavailable =>
      'Couldn\'t access search data. Try again.';

  @override
  String get searchFailedRetained =>
      'Search is unavailable. The previous photo list was kept. Try again.';

  @override
  String searchCoverage(int indexed, int total, String status) {
    final intl.NumberFormat indexedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexedString = indexedNumberFormat.format(indexed);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Sorted by relevance · Photos analyzed: $indexedString/$totalString$status';
  }

  @override
  String get analysisStorageFullSuffix => ' · Analysis storage is full';

  @override
  String get partialResults => 'Partial results';

  @override
  String get showFilmstrip => 'Show thumbnails';

  @override
  String get hideFilmstrip => 'Hide thumbnails';

  @override
  String get scrollFilmstripLeft => 'Scroll left';

  @override
  String get scrollFilmstripRight => 'Scroll right';

  @override
  String get fitImageToWindow => 'Fit to window (0 / Ctrl+0)';

  @override
  String get showImageActualSize => 'Actual size (1 / Ctrl+1)';

  @override
  String get enterViewerFullscreen => 'Full screen (F11)';

  @override
  String get exitViewerFullscreen => 'Exit full screen (Esc / F11)';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get library => 'Library';

  @override
  String get allImages => 'All photos';

  @override
  String get addFolder => 'Add folder to library';

  @override
  String get noFolder => 'No folders added yet';

  @override
  String get expandFolder => 'Expand folder';

  @override
  String get collapseFolder => 'Collapse folder';

  @override
  String get loadingFolders => 'Loading folders…';

  @override
  String get showMoreFolders => 'Show more folders';

  @override
  String get retryFolders => 'Reload folder';

  @override
  String get synchronized => 'Up to date';

  @override
  String get synchronizing => 'Updating';

  @override
  String get backgroundVerification => 'Checking';

  @override
  String get needsReconciliation => 'Update blocked';

  @override
  String get synchronizationUnconfirmed => 'Not checked yet';

  @override
  String get synchronizationRetryPending => 'Waiting to retry';

  @override
  String get continuityLiveOnly => 'Automatic updates unavailable';

  @override
  String get continuityUnavailable => 'Can\'t update automatically';

  @override
  String get sourceUnavailable => 'Unavailable';

  @override
  String get sourceAvailable => 'Available';

  @override
  String get sourceMissing => 'Folder missing';

  @override
  String get sourceOffline => 'Offline';

  @override
  String get sourceUnknown => 'Status unknown';

  @override
  String get addingSource => 'Adding';

  @override
  String get refreshingSourceDisplay => 'Refreshing';

  @override
  String get sourceAdded => 'Added';

  @override
  String get sourceDisplayReloadPending => 'Reload needed';

  @override
  String get sourceScanResultReadFailed => 'Couldn\'t read results';

  @override
  String get sourceReadingScanResult => 'Reading results';

  @override
  String get layout => 'Layout';

  @override
  String get sort => 'Sort';

  @override
  String get fileName => 'Name';

  @override
  String get newestAddedFirst => 'Recently added first';

  @override
  String get ascending => 'Ascending';

  @override
  String get descending => 'Descending';

  @override
  String get equalHeight => 'Equal height';

  @override
  String get square => 'Square';

  @override
  String get sizeMediumLong => 'Medium';

  @override
  String get more => 'More';

  @override
  String get selectAll => 'Select all';

  @override
  String get unknownCaptureDate => 'Date taken unknown';

  @override
  String get open => 'Open';

  @override
  String get viewInformation => 'View information';

  @override
  String get copyPath => 'Copy path';

  @override
  String get updateLibrary => 'Update library';

  @override
  String get relocateLibrary => 'Relocate folder';

  @override
  String get removeFromAme => 'Remove from Ame';

  @override
  String get updatingLibrary => 'Updating library…';

  @override
  String get emptyLibraryTitle => 'Build your library';

  @override
  String get emptyLibraryBody =>
      'Choose the photos you want to browse together in Ame.';

  @override
  String get importPhotos => 'Import';

  @override
  String get firstImportIncomplete => 'Folder not fully added';

  @override
  String get firstImportInProgress => 'Adding photos';

  @override
  String get firstImportInProgressDetail =>
      'Photos will appear here when the folder has been added.';

  @override
  String get pausingSource => 'Pausing';

  @override
  String get firstImportPaused => 'Adding photos paused';

  @override
  String get firstImportPausedDetail =>
      'Your progress was saved. You can continue later.';

  @override
  String get cancellingSource => 'Canceling';

  @override
  String get firstImportCancelled => 'Adding photos canceled';

  @override
  String get firstImportRetryDetail =>
      'Couldn\'t add this folder to the library.';

  @override
  String get firstImportGalleryDetail =>
      'You can add this folder again when you need it.';

  @override
  String get scanConfirmationPending => 'Couldn\'t read scan results';

  @override
  String get scanConfirmationDetail =>
      'The scanned photos can\'t be displayed yet.';

  @override
  String get readingScanResult => 'Reading scan results…';

  @override
  String get rereadScanResult => 'Read results again';

  @override
  String get galleryDisplayReloadPending => 'Couldn\'t load photos';

  @override
  String get galleryDisplayReloadDetail =>
      'The photos were added, but can\'t be displayed yet.';

  @override
  String get addFolderAwaitingScanResult =>
      'Couldn\'t read scan results. Wait before adding another folder.';

  @override
  String get addFolderAwaitingGalleryReload =>
      'Couldn\'t load the library. Wait before adding another folder.';

  @override
  String get noSearchResults => 'No matching photos';

  @override
  String get noSearchResultsHint => 'Try another name or path.';

  @override
  String get noSourceResults => 'No photos to display in this folder';

  @override
  String get noSourceResultsHint =>
      'Choose another folder or return to the library.';

  @override
  String get retryLoading => 'Reload';

  @override
  String get retryPreview => 'Reload preview';

  @override
  String get retryingPreview => 'Loading preview…';

  @override
  String get previewFormatUnrecognized => 'Unrecognized image format';

  @override
  String get previewUpdateRequired =>
      'Update the library, then reload the preview.';

  @override
  String get backToLibrary => 'Back to library';

  @override
  String get originalImageUnavailable => 'Couldn\'t open the original photo';

  @override
  String get originalImagePreviewFallback =>
      'Couldn\'t open the original. Showing the preview.';

  @override
  String get retryOriginalImage => 'Open again';

  @override
  String get viewerSourceChanged =>
      'This photo changed. Reload it to see the latest version.';

  @override
  String get viewerSourceMissing => 'This photo is no longer in the library.';

  @override
  String removingFromAme(String name) {
    return 'Removing “$name” from Ame…';
  }

  @override
  String get removingFolderDetail =>
      'The original folder and photos will be kept.';

  @override
  String get removeFolderFailed => 'Couldn\'t remove folder';

  @override
  String refreshingAfterRemoval(String name) {
    return 'Removed “$name”. Reloading…';
  }

  @override
  String get refreshingAfterRemovalDetail =>
      'The original folder and photos were kept.';

  @override
  String get removedFolderRefreshFailed =>
      'Folder removed, but photos couldn\'t be loaded';

  @override
  String get scanOverlapsStorage =>
      'This folder overlaps Ame\'s data storage. Choose another folder.';

  @override
  String get scanBusy =>
      'Another folder is updating. Wait for it to finish, then continue.';

  @override
  String get scanCancelFailed => 'Couldn\'t cancel. Try again.';

  @override
  String get parentScanIncomplete =>
      'The parent folder wasn\'t fully scanned. Check that you can open it and that the scan limit wasn\'t reached. Previously added subfolders were kept.';

  @override
  String get childScanPending =>
      'A subfolder scan is unfinished. Resume or cancel it before adding the parent folder.';

  @override
  String get childUpdateRequired =>
      'Update the existing subfolder before adding its parent.';

  @override
  String get childMergeFailed =>
      'Couldn\'t combine the existing subfolders. Check their locations and try again.';

  @override
  String get scanFolderFailed =>
      'Couldn\'t update this folder. Check that you can open it.';

  @override
  String get synchronizationRefreshFailureMessage =>
      'Reload to see the latest photos.';

  @override
  String get manualUpdateNotice => 'Some folders need a manual update';

  @override
  String get manualUpdateDetail =>
      'After reopening Ame, select Update library in the folder menu to include changes made while Ame was closed.';

  @override
  String synchronizationBlockedFolder(String name) {
    return 'Updates to “$name” are blocked';
  }

  @override
  String synchronizationUncheckedFolder(String name) {
    return '“$name” hasn\'t been checked yet';
  }

  @override
  String firstImportRequiredFolder(String name) {
    return '“$name” hasn\'t been fully added';
  }

  @override
  String get synchronizationSourceUnavailable => 'Couldn\'t open this folder.';

  @override
  String get synchronizationSourceChanged =>
      'The folder at this location has changed. Choose Relocate folder in the folder menu.';

  @override
  String get synchronizationSourceMissing =>
      'Couldn\'t find this folder. Check that its drive is connected. If the folder has moved, choose Relocate folder in the folder menu.';

  @override
  String get synchronizationSourceUnhealthy =>
      'Automatic updates were interrupted.';

  @override
  String get synchronizationSourceStarting => 'Preparing automatic updates.';

  @override
  String get synchronizationEvidenceGap =>
      'Some file changes haven\'t reached the library yet.';

  @override
  String get synchronizationCapacityExceeded =>
      'Many files changed. The library update hasn\'t finished yet.';

  @override
  String get synchronizationNeedsReconciliation =>
      'The library update hasn\'t finished yet.';

  @override
  String get synchronizationCompleted =>
      'The library now includes the folder changes.';

  @override
  String get synchronizationAutomaticRetry =>
      'Some updates are pending. Ame will retry automatically.';

  @override
  String get synchronizationRecoveryBlocked =>
      'Choose Update library in the folder menu to try again.';

  @override
  String get synchronizationLegacyRecoveryAuthorityMissing =>
      'Choose Update library in the folder menu to resume automatic updates.';

  @override
  String get synchronizationMonitoringAccessDenied =>
      'Ame can\'t read changes in this folder. Check its access permissions.';

  @override
  String get synchronizationMonitoringEventIncomplete =>
      'Couldn\'t read some file changes.';

  @override
  String get synchronizationRecoveryFailed =>
      'The folder check didn\'t finish.';

  @override
  String get synchronizationPersistenceFailed =>
      'Couldn\'t save the library update.';

  @override
  String get synchronizationPreparing => 'Preparing update';

  @override
  String get synchronizationCheckingFolder => 'Checking folder';

  @override
  String get synchronizationCheckingChanges => 'Checking changes';

  @override
  String get synchronizationUpdatingLibrary => 'Updating library';

  @override
  String get synchronizationRetryLater => 'Will retry automatically';

  @override
  String get synchronizationScanningFolder => 'Scanning folder';

  @override
  String get synchronizationUpdateIncomplete => 'Update incomplete';

  @override
  String get synchronizationComplete => 'Sync complete';

  @override
  String get synchronizationWaitingFolder => 'Waiting for folder';

  @override
  String get libraryUpdateBlocked => 'Library update blocked';

  @override
  String pendingChanges(String count) {
    return 'Changes waiting: $count';
  }

  @override
  String retryingChanges(String count) {
    return 'Changes waiting to retry: $count';
  }

  @override
  String incompleteChanges(String count) {
    return 'Unfinished updates: $count';
  }

  @override
  String get changesToCheck => 'File changes still need checking';

  @override
  String get waitingForUpdate => 'Waiting for update';

  @override
  String get checkingPhotos => 'Checking photos';

  @override
  String get loadingPhotosShort => 'Loading photos';

  @override
  String get loadingNavigationMarkers => 'Loading navigation markers';

  @override
  String get loadingThumbnails => 'Loading thumbnails';

  @override
  String get cancelled => 'Canceled';

  @override
  String get filesChanged => 'Files changed';

  @override
  String get scanCompleted => 'Scan complete.';

  @override
  String reloadRoot(String name) {
    return 'Reload $name';
  }

  @override
  String updateRoot(String name) {
    return 'Update library for $name';
  }

  @override
  String retryRoot(String name) {
    return 'Retry updating $name';
  }

  @override
  String progressPhotos(String phase, int checked, int total, int percent) {
    final intl.NumberFormat checkedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String checkedString = checkedNumberFormat.format(checked);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$phase, photos: $checkedString of $totalString, $percent%';
  }

  @override
  String progressFiles(String phase, int files, int photos) {
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);
    final intl.NumberFormat photosNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String photosString = photosNumberFormat.format(photos);

    return '$phase, files checked: $filesString, photos found: $photosString';
  }

  @override
  String get organize => 'Organize';

  @override
  String get reviewScope => 'Review scope';

  @override
  String get duplicateCleanup => 'Duplicate cleanup';

  @override
  String get organizeTools => 'Organizing tools';

  @override
  String get collapseSidebar => 'Collapse sidebar';

  @override
  String get expandSidebar => 'Expand sidebar';

  @override
  String get saveSidebarFailed => 'Couldn\'t save sidebar settings';

  @override
  String get changePhotoFailed => 'Couldn\'t switch photos';

  @override
  String removedFolders(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Removed $countString folders from Ame',
      one: 'Removed $countString folder from Ame',
    );
    return '$_temp0';
  }

  @override
  String get saveGallerySettingsFailed => 'Couldn\'t save gallery settings';

  @override
  String get filePathCopied => 'File path copied';

  @override
  String get copyPathFailed => 'Couldn\'t copy the path';

  @override
  String get confirmRemoveFolder => 'Remove folder from Ame?';

  @override
  String confirmRemoveFolderDetail(String name) {
    return 'Photos in “$name” will no longer appear in Ame. The original folder and its photos will be kept.';
  }

  @override
  String removedFolder(String name) {
    return 'Removed “$name” from Ame';
  }

  @override
  String get seekDateFailed => 'Couldn\'t go to the selected date';

  @override
  String get scrollUp => 'Scroll up';

  @override
  String scrollPosition(int percent) {
    return 'Scroll position: $percent%';
  }

  @override
  String get scrollDown => 'Scroll down';

  @override
  String get createAlbum => 'New album';

  @override
  String get renameAlbum => 'Rename album';

  @override
  String changeAlbumIcon(String name) {
    return 'Change icon for $name';
  }

  @override
  String get confirmDeleteAlbum => 'Delete album?';

  @override
  String get save => 'Save';

  @override
  String get saving => 'Saving';

  @override
  String get deleteAlbumImpact =>
      'Photos in this album will be marked as “No action needed”. Files and favorites will be kept.';

  @override
  String get albumName => 'Album name';

  @override
  String get chooseAlbumIcon => 'Choose album icon';

  @override
  String get albumIconTravel => 'Travel';

  @override
  String get albumIconNature => 'Nature';

  @override
  String get albumIconPets => 'Pets';

  @override
  String get albumIconPeople => 'People';

  @override
  String get albumIconFood => 'Food';

  @override
  String get albumIconArt => 'Art';

  @override
  String get albumIconWork => 'Work';

  @override
  String get albumIconStudy => 'Study';

  @override
  String get albumIconGames => 'Games';

  @override
  String get albumIconMusic => 'Music';

  @override
  String get albumIconMemories => 'Memories';

  @override
  String get albumIconCamera => 'Camera';

  @override
  String get albumIconBook => 'Books';

  @override
  String get albumIconMood => 'Expressions';

  @override
  String get albumIconScreenshot => 'Screenshots';

  @override
  String get albumIconCode => 'Code';

  @override
  String get albumIconChat => 'Chats';

  @override
  String get albumIconLandscape => 'Mountains';

  @override
  String get albumIconBeach => 'Beach';

  @override
  String get albumIconFlowers => 'Flowers';

  @override
  String get albumIconCity => 'City';

  @override
  String get albumIconHome => 'Home';

  @override
  String get albumIconCar => 'Vehicles';

  @override
  String get albumIconSports => 'Sports';

  @override
  String get albumIconShopping => 'Shopping';

  @override
  String get albumIconDocuments => 'Documents';

  @override
  String get albumIconMap => 'Maps';

  @override
  String get albumIconStar => 'Star';

  @override
  String get albumIconHeart => 'Heart';

  @override
  String confirmDeleteAlbums(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $countString albums?',
      one: 'Delete $countString album?',
    );
    return '$_temp0';
  }

  @override
  String get deleteAlbumsImpact =>
      'Photos in these albums will be marked as “No action needed”. Files and favorites will be kept.';

  @override
  String get deleteAlbum => 'Delete album';

  @override
  String get selectPageAlbums => 'Select all albums on this page';

  @override
  String get selectAllAlbums => 'Select all albums';

  @override
  String get deleteSelectedAlbums => 'Delete selected albums';

  @override
  String get albumsEmpty => 'No albums yet';

  @override
  String get previousPage => 'Previous page';

  @override
  String get nextPage => 'Next page';

  @override
  String get albumsUnavailable => 'Couldn\'t load albums';

  @override
  String get changeIcon => 'Change icon';

  @override
  String get chooseAlbum => 'Choose album';

  @override
  String get updatingAlbums => 'Updating albums';

  @override
  String get createFirstAlbum => 'Create an album first.';

  @override
  String get loadingAlbums => 'Loading albums';

  @override
  String get loadingRuleAlbums => 'Loading rule albums';

  @override
  String get albumsLoadFailed => 'Couldn\'t load albums.';

  @override
  String get removeFromAlbum => 'Remove from album';

  @override
  String get albumGroupConflict =>
      'This group has conflicting albums. Choose an album.';

  @override
  String get albumDetailsUnavailable =>
      'Couldn\'t read album details. Select to retry.';

  @override
  String get albumsSidebarHint =>
      'Choose Favorites or an album in the sidebar, or create an album.';

  @override
  String get file => 'File';

  @override
  String get path => 'Path';

  @override
  String get fileType => 'Type';

  @override
  String get imageDimensions => 'Dimensions';

  @override
  String get size => 'Size';

  @override
  String get cameraMake => 'Camera make';

  @override
  String get cameraModel => 'Camera model';

  @override
  String get timeTaken => 'Time taken';

  @override
  String get timeSource => 'Time source';

  @override
  String get timeCreated => 'Time created';

  @override
  String get timeModified => 'Time modified';

  @override
  String get cameraOriginalTime => 'Original camera timestamp';

  @override
  String get digitizedTime => 'Digitized time';

  @override
  String get photoRecordedTime => 'Recorded image time';

  @override
  String get loadingAlbumAssignments => 'Loading album assignments';

  @override
  String get conflictAlbumsUnavailable =>
      'Couldn\'t read the albums in this conflict.';

  @override
  String get albumAssignmentsUpdated => 'Album assignments updated.';

  @override
  String get conflictAlbums => 'Albums in conflict';

  @override
  String deletedAlbumName(String name) {
    return '$name (deleted)';
  }

  @override
  String get similarKind => 'Similar';

  @override
  String get duplicateKind => 'Duplicate';

  @override
  String deletePhotoKind(String kind) {
    return 'Delete photos ($kind)';
  }

  @override
  String get saveSelectionFailed => 'Couldn\'t save selection';

  @override
  String get tryAgain => 'Try again.';

  @override
  String similarPhotoCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString similar photos',
      one: '$countString similar photo',
    );
    return '$_temp0';
  }

  @override
  String get updatingFileLocations => 'Updating file locations';

  @override
  String get deleteSimilarPhotos => 'Delete similar photos';

  @override
  String get deleteDuplicatePhotos => 'Delete duplicate photos';

  @override
  String get deleteSelected => 'Delete selected';

  @override
  String get loadingFileLocations => 'Loading file locations';

  @override
  String get checkingPhotoContent => 'Checking photo content';

  @override
  String get favoritesUnavailable => 'Couldn\'t read favorite status';

  @override
  String get savingChanges => 'Saving changes';

  @override
  String get loadingFavoriteStatus => 'Loading favorite status';

  @override
  String get removeFavorite => 'Remove from favorites';

  @override
  String get addFavorite => 'Add to favorites';

  @override
  String get readingPhotos => 'Reading photos';

  @override
  String photoOperation(String action) {
    return '$action photos';
  }

  @override
  String fileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files',
      one: '$countString file',
    );
    return '$_temp0';
  }

  @override
  String get destinationFolder => 'Destination folder';

  @override
  String get change => 'Change';

  @override
  String get folderStructure => 'Folder structure';

  @override
  String get fileNameLabel => 'File name';

  @override
  String get permanentDeleteWarning =>
      'These files will be permanently deleted. They can\'t be recovered from the Recycle Bin.';

  @override
  String get recycleWarning =>
      'These files will be moved to the Windows Recycle Bin.';

  @override
  String get deletePermanently => 'Delete permanently';

  @override
  String get back => 'Back';

  @override
  String get operationReport => 'Operation report';

  @override
  String get affectedFiles => 'Affected files';

  @override
  String selectedCountShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString selected';
  }

  @override
  String get reportFile => 'Report file';

  @override
  String get reportHistoryUnavailable =>
      'Couldn\'t read report history. Try again.';

  @override
  String get loadingReport => 'Loading report';

  @override
  String get noExportHistory => 'No exports yet';

  @override
  String get reportPending => 'Report hasn\'t been created';

  @override
  String get noReportNeeded =>
      'All files processed as planned. No report needed.';

  @override
  String get reportWriteFailedStatus =>
      'Couldn\'t write the report. File operation results were kept.';

  @override
  String get createReport => 'Create report';

  @override
  String get regenerate => 'Generate again';

  @override
  String get updatingReport => 'Updating report';

  @override
  String get stop => 'Stop';

  @override
  String get viewHistory => 'View history';

  @override
  String get noExceptionsReport =>
      'There were no exceptions. A report isn\'t needed.';

  @override
  String get loadingOperationHistory => 'Loading operation history';

  @override
  String verifiedFiles(int checked, int total) {
    final intl.NumberFormat checkedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String checkedString = checkedNumberFormat.format(checked);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Files checked: $checkedString of $totalString';
  }

  @override
  String get reportSavedDestination =>
      'The report was saved in the destination folder.';

  @override
  String processedFiles(int processed, int total) {
    final intl.NumberFormat processedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String processedString = processedNumberFormat.format(processed);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Files processed: $processedString of $totalString';
  }

  @override
  String get fileHistoryUnavailable =>
      'Couldn\'t read file operation history. Try again.';

  @override
  String get confirmContinueMove => 'Continue moving this file?';

  @override
  String get continueMove => 'Continue move';

  @override
  String get fileOperationHistory => 'File operation history';

  @override
  String get updatingFileRecords => 'Updating file records';

  @override
  String get fileRecords => 'File records';

  @override
  String get loadingFileRecords => 'Loading file records';

  @override
  String get noFileOperations => 'No file operations yet';

  @override
  String get fileOperationDetails => 'File operation details';

  @override
  String get checkResults => 'Check results';

  @override
  String get recycleBinOpenFailed =>
      'Couldn\'t open the Recycle Bin. Open it from the Windows desktop.';

  @override
  String get openRecycleBin => 'Open Recycle Bin';

  @override
  String get duplicatesOnly => 'Duplicates only';

  @override
  String get similarOnly => 'Similar photos only';

  @override
  String get mergeDuplicates => 'Group duplicates';

  @override
  String removeFilter(String label) {
    return 'Remove $label';
  }

  @override
  String selectedItems(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items selected',
      one: '$countString item selected',
    );
    return '$_temp0';
  }

  @override
  String duplicateGroupCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString duplicate groups',
      one: '$countString duplicate group',
    );
    return '$_temp0';
  }

  @override
  String similarGroupCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString similar groups',
      one: '$countString similar group',
    );
    return '$_temp0';
  }

  @override
  String deduplicatedCount(String summary, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString unique photos',
      one: '$countString unique photo',
    );
    return '$summary · $_temp0';
  }

  @override
  String organizationCounts(
    int total,
    int organized,
    int pending,
    int ignored,
  ) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);
    final intl.NumberFormat organizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String organizedString = organizedNumberFormat.format(organized);
    final intl.NumberFormat pendingNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String pendingString = pendingNumberFormat.format(pending);
    final intl.NumberFormat ignoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String ignoredString = ignoredNumberFormat.format(ignored);

    return 'Photos: $totalString · Organized: $organizedString · To organize: $pendingString · No action needed: $ignoredString';
  }

  @override
  String get organizationMode => 'Organization mode';

  @override
  String get noPendingPhotos => 'No photos to organize';

  @override
  String get noDeferredPhotos => 'No photos to organize later';

  @override
  String get noOrganizationNeededPhotos =>
      'No photos marked as “No action needed”';

  @override
  String get organizationEmptyHint =>
      'Switch queues or choose another page from the sidebar.';

  @override
  String get noCategoryPhotos => 'No photos in this category yet';

  @override
  String get categoryEmptyHint =>
      'Choose another category or return to the library.';

  @override
  String get noAlbumPhotos => 'No photos in this album yet';

  @override
  String get albumEmptyHint =>
      'Open a photo in the library to add it to an album.';

  @override
  String get noFavoritePhotos => 'No favorites yet';

  @override
  String get favoritesEmptyHint => 'Open a photo to add it to favorites.';

  @override
  String get filmstripSettingFailed =>
      'Couldn\'t save thumbnail settings. Try again.';

  @override
  String photoPosition(int position, int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$position of $totalString';
  }

  @override
  String clearFilter(String label) {
    return 'Clear $label';
  }

  @override
  String get hide => 'Hide';

  @override
  String get downloadSmartModel => 'Download smart album model';

  @override
  String get smartModelDownloadDetail =>
      'The models classify photos and support content search. Total size is about 504 MB.';

  @override
  String get downloadAndEnable => 'Download and enable';

  @override
  String get folders => 'Folders';

  @override
  String get removeSelectedFolders => 'Remove selected folders from Ame';

  @override
  String get resizeSidebar => 'Resize sidebar';

  @override
  String pixelCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString pixels',
      one: '$countString pixel',
    );
    return '$_temp0';
  }

  @override
  String get undoAction => 'Undo action';

  @override
  String get redoAction => 'Redo action';

  @override
  String get historyLoadRetry =>
      'Couldn\'t load action history. Select to retry.';

  @override
  String get organizationOptions => 'Organization options';

  @override
  String get albumsAndFavoritesUnavailable =>
      'Couldn\'t read albums and favorites';

  @override
  String get reopenMenuRetry => 'Reopen the menu to try again.';

  @override
  String get copyToFolder => 'Copy to folder';

  @override
  String get moveToFolder => 'Move to folder';

  @override
  String get photoListFailed => 'Couldn\'t load the photo list';

  @override
  String get continueOrganizing => 'Continue organizing';

  @override
  String get toOrganize => 'To organize';

  @override
  String photosRelatedTo(String name) {
    return 'Photos related to $name';
  }

  @override
  String get selectedAlbumConflict =>
      'Some selected photos have conflicting albums. Choose one album.';

  @override
  String get actionFailed => 'Couldn\'t finish the action';

  @override
  String get favorite => 'Favorite';

  @override
  String get preparing => 'Preparing';

  @override
  String selectionProgress(String phase, int completed, int total) {
    final intl.NumberFormat completedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String completedString = completedNumberFormat.format(completed);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$phase ($completedString/$totalString)';
  }

  @override
  String get processing => 'Processing';

  @override
  String itemsCompleted(int completed, int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Items completed: $completed of $totalString.';
  }

  @override
  String get sortOrderSaveFailed =>
      'Couldn\'t save the new order. Drag the item again.';

  @override
  String confirmRemoveFolders(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remove $countString folders from Ame?',
      one: 'Remove $countString folder from Ame?',
    );
    return '$_temp0';
  }

  @override
  String get removeFoldersImpact =>
      'Photos in these folders will disappear from Ame. Album assignments, favorites and organization records unique to these folders will be removed. Copies in other sources will keep their records. Your original folders and files will be kept.';

  @override
  String selectedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString selected';
  }

  @override
  String get selectedLong => 'Selected';

  @override
  String get selectedShort => 'Selected';

  @override
  String get deselectAll => 'Deselect all';

  @override
  String selectAllNamed(String label) {
    return 'Select all $label';
  }

  @override
  String collapseSection(String section) {
    return 'Collapse $section';
  }

  @override
  String expandSection(String section) {
    return 'Expand $section';
  }

  @override
  String deselectNamed(String name) {
    return 'Deselect $name';
  }

  @override
  String selectNamed(String name) {
    return 'Select $name';
  }

  @override
  String get noClassificationResults => 'No classification results yet';

  @override
  String get downloadModel => 'Download model';

  @override
  String get loadingSmartAlbums => 'Loading smart albums';

  @override
  String get categoriesUnavailable => 'Couldn\'t load categories';

  @override
  String recentlyAddedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString photos',
      one: '$countString photo',
    );
    return 'Recently added · $_temp0';
  }

  @override
  String previouslyAddedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString photos',
      one: '$countString photo',
    );
    return 'Added earlier · $_temp0';
  }

  @override
  String get recentlyAdded => 'Recently added';

  @override
  String get previouslyAdded => 'Earlier';

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Resume';

  @override
  String get libraryUpdates => 'Library updates';

  @override
  String get clearFinishedTasks => 'Clear finished tasks';

  @override
  String cancelRootUpdate(String name) {
    return 'Cancel update for $name';
  }

  @override
  String closeRootUpdate(String name) {
    return 'Dismiss update for $name';
  }

  @override
  String rootUpdateProgress(String name) {
    return 'Update progress for $name';
  }

  @override
  String categoryLabel(String name) {
    return 'Category: $name';
  }

  @override
  String get previousPhotoShortcut => 'Previous photo (←)';

  @override
  String get nextPhotoShortcut => 'Next photo (→)';

  @override
  String get photoCopied => 'Photo copied to clipboard';

  @override
  String get photoTooLargeToCopy =>
      'This photo is too large to copy to the clipboard';

  @override
  String get copyPhotoFailed => 'Couldn\'t copy the photo. Try again.';

  @override
  String get reloadThumbnails => 'Reload thumbnails';

  @override
  String get toggleFullscreenFailed =>
      'Couldn\'t switch full screen. Try again.';

  @override
  String get readingPhotoStatus => 'Reading photo status';

  @override
  String get rereadPhotoStatus => 'Read photo status again';

  @override
  String get copyPhoto => 'Copy photo';

  @override
  String get defaultApplication => 'Default app';

  @override
  String get chooseAnotherApplication => 'Choose another app';

  @override
  String get openPhotoInApplicationFailed =>
      'Couldn\'t open the photo in another app';

  @override
  String get rotateClockwise => 'Rotate clockwise 90°';

  @override
  String get zoomOutShortcut => 'Zoom out (- / Ctrl+-)';

  @override
  String get zoomInShortcut => 'Zoom in (+ / Ctrl++)';

  @override
  String get archiveFileType => 'Ame organization records';

  @override
  String get exportAction => 'Export';

  @override
  String get chooseBackup => 'Choose backup';

  @override
  String get inspect => 'Check';

  @override
  String get restore => 'Restore';

  @override
  String get preparingBackup => 'Preparing backup';

  @override
  String get exportingArchive => 'Exporting organization records';

  @override
  String get checkingBackup => 'Checking backup';

  @override
  String get linkingPhotos => 'Matching photos in the library';

  @override
  String get restoringArchive => 'Restoring organization records';

  @override
  String archiveInProgress(String operation) {
    return 'Organization records: $operation in progress';
  }

  @override
  String get archiveOutsideLibrary =>
      'Choose a location outside the library and Ame data folders.';

  @override
  String get archiveFileExists =>
      'A file with this name already exists. Choose another name.';

  @override
  String get archiveVersionUnsupported =>
      'This backup version isn\'t supported. Choose a compatible backup.';

  @override
  String get archiveInvalid =>
      'This backup is incomplete or invalid. Choose another backup.';

  @override
  String get archiveLibraryChanged =>
      'The library or its records changed. Check the backup again before restoring.';

  @override
  String get archiveChanged =>
      'The selected backup changed. Check it again before restoring.';

  @override
  String get archiveAlreadyRunning =>
      'Another backup operation is running. Try again later.';

  @override
  String get archiveUnreadable =>
      'Download the full backup file, then try again.';

  @override
  String get archiveIoFailed =>
      'Couldn\'t access the backup. Check the selected file and destination, then try again.';

  @override
  String get archiveTemporarySpaceInsufficient =>
      'There\'s not enough temporary space to process this backup. Free space on the disk containing your library data, then try again.';

  @override
  String get archiveTemporarySpaceUnavailable =>
      'Couldn\'t check free space on the library-data disk used for temporary backup files. Make sure that disk is available, then try again.';

  @override
  String get archiveConflictsWithCurrent =>
      'This backup conflicts with existing records. Your current records were kept. Choose another backup.';

  @override
  String get archiveResultUnknown => 'Couldn\'t confirm the result. Try again.';

  @override
  String get settingsSaveRetry => 'Couldn\'t save settings. Try again.';

  @override
  String get unreadable => 'Couldn\'t read';

  @override
  String get askBeforeAdding => 'Ask before adding to an album';

  @override
  String get askBeforeAddingHelp => 'Choose the destination album each time';

  @override
  String get defaultAlbum => 'Default album';

  @override
  String get defaultAlbumHelp =>
      'If no default is set, Ame asks before adding photos.';

  @override
  String get analysisDeviceFailed => 'Couldn\'t switch analysis devices';

  @override
  String get analysisDeviceRetry =>
      'Choose a device again. If photo analysis still fails, try the CPU.';

  @override
  String get analysisDevice => 'Analysis device';

  @override
  String get analysisDeviceAutomatic => 'Automatic';

  @override
  String get analysisDeviceCpu => 'CPU';

  @override
  String get analysisGpuUnavailable => 'GPU unavailable';

  @override
  String get loadingSettings => 'Loading settings';

  @override
  String get settingsReadFailed => 'Couldn\'t read settings. Try again.';

  @override
  String get switchingAnalysisDevice => 'Switching analysis device';

  @override
  String get smartAlbumsCpu => 'Use the CPU for photo analysis';

  @override
  String smartAlbumsDevice(String name) {
    return 'Current analysis device: $name';
  }

  @override
  String get smartAlbumsPreferGpu =>
      'Use a GPU when available, otherwise use the CPU';

  @override
  String get smartAlbumsSelectedGpu =>
      'Use the CPU if the selected GPU is unavailable';

  @override
  String get restoreOrganizationRecords => 'Restore organization records';

  @override
  String createdAt(String timestamp) {
    return 'Created: $timestamp';
  }

  @override
  String albumCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString albums',
      one: '$countString album',
    );
    return '$_temp0';
  }

  @override
  String photoGroupCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString photo groups',
      one: '$countString photo group',
    );
    return '$_temp0';
  }

  @override
  String favoriteGroupCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString favorite groups',
      one: '$countString favorite group',
    );
    return '$_temp0';
  }

  @override
  String duplicateChoiceCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString duplicate choices',
      one: '$countString duplicate choice',
    );
    return '$_temp0';
  }

  @override
  String matchedGroups(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString groups can be matched',
      one: '$countString group can be matched',
    );
    return '$_temp0';
  }

  @override
  String unmatchedGroups(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString unmatched groups',
      one: '$countString unmatched group',
    );
    return '$_temp0';
  }

  @override
  String albumConflictCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString album conflicts',
      one: '$countString album conflict',
    );
    return '$_temp0';
  }

  @override
  String unresolvedCopies(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString preferred copies can\'t be matched yet',
      one: '$countString preferred copy can\'t be matched yet',
    );
    return '$_temp0';
  }

  @override
  String get includesOrganizationPosition =>
      'Includes your place in organization mode';

  @override
  String get restoreKeepsChoices =>
      'Your current choices and place will be kept. Original photos stay where they are.';

  @override
  String get unmatchedAwaitPhotos =>
      'Unmatched records will be kept until their photos can be matched.';

  @override
  String get filePickerFailed => 'Couldn\'t open the file picker';

  @override
  String get exportOrganizationRecords => 'Export organization records';

  @override
  String get exportArchiveHelp =>
      'Back up albums, favorites and organization progress. Original photos are excluded.';

  @override
  String get restoreArchiveHelp =>
      'Restore from a backup and keep your current choices';

  @override
  String get viewBackup => 'View backup';

  @override
  String get chooseFile => 'Choose file';

  @override
  String get noUnlinkedRecords => 'No matching unlinked records';

  @override
  String get unlinkedLessThanDay => 'Unlinked for less than a day';

  @override
  String unlinkedDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Unlinked for $days days',
      one: 'Unlinked for $days day',
    );
    return '$_temp0';
  }

  @override
  String unlinkedRange(String shortest, int longest) {
    return 'Unlinked for $shortest–$longest days';
  }

  @override
  String get lessThanOne => 'less than 1';

  @override
  String get clearUnlinkedRecords => 'Clear unlinked records';

  @override
  String get checkingRecords => 'Checking records';

  @override
  String get cleanupScope => 'Records to clear';

  @override
  String get unlinkedNinetyDays => 'Unlinked for more than 90 days';

  @override
  String get unlinkedThirtyDays => 'Unlinked for more than 30 days';

  @override
  String get allUnlinkedRecords => 'All unlinked records';

  @override
  String get checkFailedRetry => 'Couldn\'t finish the check. Try again.';

  @override
  String get checkCancelled => 'Check canceled';

  @override
  String get clearRecords => 'Clear records';

  @override
  String cleanupCounts(int groups, int choices) {
    final intl.NumberFormat groupsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String groupsString = groupsNumberFormat.format(groups);
    final intl.NumberFormat choicesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String choicesString = choicesNumberFormat.format(choices);

    return 'Photo groups: $groupsString · Duplicate choices: $choicesString';
  }

  @override
  String cleanupAlbumGroups(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Groups with an album: $countString';
  }

  @override
  String cleanupFavoriteGroups(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Favorite groups: $countString';
  }

  @override
  String cleanupProgressGroups(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Groups with organization progress: $countString';
  }

  @override
  String cleanupClassificationGroups(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Groups with classification records: $countString';
  }

  @override
  String get cleanupRecordImpact =>
      'Albums and original photos will be kept. Importing the photos again won\'t restore these records.';

  @override
  String get cleanupUndoWarning =>
      'Clearing these records can\'t be undone. To restore them, use a backup you exported earlier.';

  @override
  String get cleanupRecordsHelp =>
      'Check albums, favorites and organization records that can\'t be matched to a photo';

  @override
  String get cleanUp => 'Clean up';

  @override
  String get stopNotConfirmed => 'The task hasn\'t stopped. Try again.';

  @override
  String get clearingRecords => 'Clearing records';

  @override
  String get checkAgain => 'Check again';

  @override
  String get recordsChanged =>
      'The records changed. Check them again before confirming.';

  @override
  String get cleanupResultUnknown =>
      'Couldn\'t confirm the cleanup result. Try again.';

  @override
  String get confirmClearThumbnails => 'Clear thumbnails?';

  @override
  String get confirmClearOldThumbnails => 'Clear the old thumbnail folder?';

  @override
  String get oldThumbnailFolder => 'Old thumbnail folder';

  @override
  String get clearThumbnailsImpact =>
      'This removes cached thumbnails. Your original photos are kept. Thumbnails may take a while to rebuild the next time you open the library.';

  @override
  String get clearOldThumbnailsImpact =>
      'Only thumbnails managed by Ame in this folder will be removed. Original photos and other files will be kept.';

  @override
  String get startCleanup => 'Start cleanup';

  @override
  String get cleanupAlreadyFinished => 'Cleanup has already finished.';

  @override
  String get loadingStorageSettings => 'Loading storage settings';

  @override
  String get checkingStoragePaths =>
      'Checking the library data and thumbnail locations';

  @override
  String get storageSettingsUnavailable => 'Couldn\'t read storage settings';

  @override
  String get storageRestartRequired =>
      'Restart Ame to apply the new storage settings';

  @override
  String get existingFilesKept => 'Existing files stay in place';

  @override
  String get catalogStorageLocation => 'Library data location';

  @override
  String catalogStorageHelp(String path) {
    return 'Stores the library index and scan results\n$path';
  }

  @override
  String storageUsageWithDetail(String size, String detail) {
    return 'Using $size$detail';
  }

  @override
  String storageUsageDetail(String live, String reclaimable) {
    return ', about $live in use and $reclaimable reclaimable';
  }

  @override
  String get catalogLocationLocked => 'Can\'t change while a library exists';

  @override
  String get starting => 'Starting';

  @override
  String get cleanupNotNeeded => 'No cleanup needed';

  @override
  String get thumbnailLocation => 'Thumbnail location';

  @override
  String thumbnailStorageHelp(String path) {
    return 'Stores previews that can be rebuilt when needed\n$path';
  }

  @override
  String get retiredThumbnailDirectory => 'Previous thumbnail folder';

  @override
  String retiredThumbnailsHelp(String path) {
    return 'The new folder is in use. Confirm cleanup to remove Ame\'s thumbnails from the previous folder.\n$path';
  }

  @override
  String get cleaning => 'Cleaning up';

  @override
  String get cleanOldFolder => 'Clean up old folder';

  @override
  String get thumbnailBudget => 'Maximum thumbnail storage';

  @override
  String get thumbnailBudgetHelp =>
      'At the limit, unused thumbnails are removed automatically. Original photos are kept.';

  @override
  String storageUsage(String size) {
    return 'Using $size';
  }

  @override
  String get storageSaveFailed => 'Couldn\'t save storage settings';

  @override
  String get storageOverlapsSource =>
      'This storage location overlaps an added photo folder. Choose a separate folder for storage.';

  @override
  String get storageErrorDetails => 'View error details';

  @override
  String get storageHideErrorDetails => 'Hide error details';

  @override
  String get catalogMaintenanceStatusError =>
      'Couldn\'t read library maintenance status';

  @override
  String get thumbnailCleanupStatusError =>
      'Couldn\'t read thumbnail cleanup status';

  @override
  String get storageLocationPending =>
      'The current storage location stays in use until this finishes';

  @override
  String get optimizeCatalog => 'Optimize library storage';

  @override
  String get catalogWaiting => 'Library storage waiting for optimization';

  @override
  String get catalogInspecting => 'Checking library data';

  @override
  String get catalogWaitingIdle =>
      'Waiting for idle time to optimize library storage';

  @override
  String get catalogCheckingSpace => 'Checking space for optimization';

  @override
  String get catalogOptimizing => 'Optimizing the library database';

  @override
  String get catalogReclaiming => 'Reclaiming library storage';

  @override
  String get catalogOptimized => 'Library storage optimized';

  @override
  String get catalogOptimizationCancelled => 'Library optimization canceled';

  @override
  String get catalogOptimizationFailed => 'Library optimization failed';

  @override
  String reclaimableSpace(String size) {
    return 'About $size can be reclaimed';
  }

  @override
  String get catalogAutoReclaim =>
      'After a library is removed, Ame reclaims unused database space in the background. Original photos are kept.';

  @override
  String get catalogRemovalApplied =>
      'The library was removed. Background optimization will begin shortly.';

  @override
  String get catalogEstimating =>
      'Calculating storage in use and reclaimable space';

  @override
  String get catalogBusyWait =>
      'A library operation is in progress. Optimization will resume automatically.';

  @override
  String get catalogCheckingTempSpace =>
      'Checking the temporary disk space needed to rebuild the database';

  @override
  String catalogConverting(String size) {
    return 'Converting the database to reclaim about $size. A percentage isn\'t available during this step.';
  }

  @override
  String catalogReleasedRemaining(String released, String remaining) {
    return 'Reclaimed $released, about $remaining remaining';
  }

  @override
  String catalogReleased(String released) {
    return 'Reclaimed $released. Existing library data was kept.';
  }

  @override
  String get catalogStopped =>
      'Optimization stopped. The removal and existing data are preserved. You can try again later.';

  @override
  String get catalogRetryLater =>
      'Couldn\'t finish optimizing the library. Try again later.';

  @override
  String spaceRequired(String requiredSize, String available) {
    return 'Needs $requiredSize, $available available';
  }

  @override
  String get thumbnails => 'Thumbnails';

  @override
  String cleaningSubject(String subject) {
    return 'Cleaning up: $subject';
  }

  @override
  String cleanupSubjectComplete(String subject) {
    return 'Cleanup complete: $subject';
  }

  @override
  String cleanupSubjectCancelled(String subject) {
    return 'Cleanup canceled: $subject';
  }

  @override
  String cleanupSubjectFailed(String subject) {
    return 'Cleanup failed: $subject';
  }

  @override
  String get clearThumbnails => 'Clear thumbnails';

  @override
  String get thumbnailCleanupHelp =>
      'Thumbnails will be rebuilt when needed. Original photos are kept.';

  @override
  String get countingThumbnails => 'Counting thumbnails that can be removed';

  @override
  String cleanupFileProgress(String processed, String total, String size) {
    return 'Files processed: $processed of $total, $size reclaimed';
  }

  @override
  String cleanupFilesRemoved(String count, String size) {
    return 'Files removed: $count, space reclaimed: $size';
  }

  @override
  String cleanupBeforeStop(String count) {
    return 'Files removed before stopping: $count. Original photos were kept.';
  }

  @override
  String get thumbnailCleanupFailed => 'Couldn\'t finish clearing thumbnails';

  @override
  String cleanupFailedFiles(String count) {
    return 'Files that could not be removed: $count';
  }

  @override
  String get chooseThisFolder => 'Choose this folder';

  @override
  String get catalogCleanupAlreadyFinished =>
      'Library optimization has already finished.';

  @override
  String folderStatus(String name, String status) {
    return '“$name”: $status';
  }

  @override
  String galleryDay(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString';
  }

  @override
  String galleryMonth(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMM(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString';
  }

  @override
  String eventDateTime(DateTime date, DateTime time) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);
    final intl.DateFormat timeDateFormat = intl.DateFormat.jm(localeName);
    final String timeString = timeDateFormat.format(time);

    return '$dateString $timeString';
  }

  @override
  String labelAndValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get inlineListSeparator => ', ';

  @override
  String get clauseSeparator => ', ';

  @override
  String get sentenceSeparator => '. ';

  @override
  String listSentence(String items) {
    return '$items.';
  }

  @override
  String get categoryIllustration => 'Illustration';

  @override
  String get categoryComic => 'Comics';

  @override
  String get categoryMeme => 'Memes';

  @override
  String get categoryScreenshot => 'Screenshots';

  @override
  String get categoryPhoto => 'Photography';

  @override
  String get categoryOther => 'Other';

  @override
  String get categoryCatsPhoto => 'Cats';

  @override
  String get categoryCatsMeme => 'Cat memes';

  @override
  String get categoryDogsPhoto => 'Dogs';

  @override
  String get categoryDogsMeme => 'Dog memes';

  @override
  String get categoryRabbitsPhoto => 'Rabbits';

  @override
  String get categoryBirdsPhoto => 'Birds';

  @override
  String get categoryWildlifePhoto => 'Wildlife';

  @override
  String get categoryAnimalCharactersIllustration =>
      'Animal character illustrations';

  @override
  String get categoryAnimalCharactersMeme => 'Animal character memes';

  @override
  String get categoryAnimalEaredCharactersIllustration =>
      'Animal-eared character illustrations';

  @override
  String get categoryAnimalEaredCharactersMeme =>
      'Animal-eared character memes';

  @override
  String get categoryPortraitsPhoto => 'Portraits';

  @override
  String get categoryGroupsPhoto => 'Group photos';

  @override
  String get categoryCostumesPhoto => 'Cosplay';

  @override
  String get categoryPerformancesPhoto => 'Stage performances';

  @override
  String get categorySportsPhoto => 'Sports';

  @override
  String get categoryChildrenPlayingPhoto => 'Children at play';

  @override
  String get categoryToysPhoto => 'Toys and figures';

  @override
  String get categoryToysMeme => 'Toy memes';

  @override
  String get categoryFoodPhoto => 'Food';

  @override
  String get categoryMountainsPhoto => 'Mountain landscapes';

  @override
  String get categoryMountainsIllustration => 'Mountain illustrations';

  @override
  String get categoryCoastPhoto => 'Coastal landscapes';

  @override
  String get categoryCoastIllustration => 'Coastal illustrations';

  @override
  String get categoryForestsPhoto => 'Forests';

  @override
  String get categoryForestsIllustration => 'Forest illustrations';

  @override
  String get categoryFlowersPhoto => 'Flowers and plants';

  @override
  String get categoryCityArchitecturePhoto => 'Cities and architecture';

  @override
  String get categoryCityArchitectureIllustration =>
      'Architectural illustrations';

  @override
  String get categoryInteriorsPhoto => 'Interiors';

  @override
  String get categoryConstructionPhoto => 'Construction';

  @override
  String get categoryVehiclesPhoto => 'Vehicles';

  @override
  String get categoryProgrammingScreenshot => 'Code screenshots';

  @override
  String get categoryMessagingScreenshot => 'Chat conversations';

  @override
  String get categoryGamingScreenshot => 'Game screenshots';

  @override
  String get categoryDocumentReadingScreenshot => 'Document screenshots';

  @override
  String get categoryDocumentReadingOther => 'Documents';

  @override
  String get categoryApplicationInterfacesScreenshot => 'App interfaces';

  @override
  String get categoryMapsScreenshot => 'Map screenshots';

  @override
  String get categoryMapsOther => 'Maps';

  @override
  String get categoryTablesChartsScreenshot => 'Chart screenshots';

  @override
  String get categoryTablesChartsOther => 'Tables and charts';

  @override
  String get categoryNotesOther => 'Handwritten notes';

  @override
  String get categoryMathematicsOther => 'Mathematics';

  @override
  String get categoryMusicOther => 'Sheet music';

  @override
  String get categoryShoppingScreenshot => 'Shopping pages';

  @override
  String get categoryReceiptsOther => 'Receipts and tickets';

  @override
  String get categoryInterfaceDesignOther => 'Interface design';

  @override
  String get categoryLogosOther => 'Logos and icons';

  @override
  String get categoryFilmScreenshot => 'Film and TV stills';

  @override
  String get categoryFilmMeme => 'Film and TV memes';

  @override
  String modelDownloadProgress(int percent, double received, double total) {
    final intl.NumberFormat receivedNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String receivedString = receivedNumberFormat.format(received);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String totalString = totalNumberFormat.format(total);

    return '$percent% · $receivedString / $totalString MB';
  }

  @override
  String photoTimestamp(DateTime date, DateTime time) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);
    final intl.DateFormat timeDateFormat = intl.DateFormat.jms(localeName);
    final String timeString = timeDateFormat.format(time);

    return '$dateString $timeString';
  }

  @override
  String get smartAlbumTerms => 'Smart album terms';

  @override
  String get editSmartAlbumTerms => 'Edit smart album terms';

  @override
  String get addSmartAlbumTerm => 'Add term';

  @override
  String get editSmartAlbumTerm => 'Edit term';

  @override
  String get deleteSmartAlbumTerm => 'Delete term';

  @override
  String get restoreSmartAlbumTerm => 'Restore defaults';

  @override
  String get allSmartAlbumTerms => 'All';

  @override
  String get builtInSmartAlbumTerm => 'Built-in';

  @override
  String get customSmartAlbumTerm => 'Custom';

  @override
  String get noMatchingSmartAlbumTerms => 'No terms to show.';

  @override
  String get restoreAllSmartAlbumTerms => 'Restore all built-in terms';

  @override
  String get restoreAllSmartAlbumTermsImpact =>
      'Restore the default names, icons and feature descriptions of all built-in terms. Custom terms and which terms are enabled will stay the same.';

  @override
  String get smartAlbumTermsChanged =>
      'Some terms have changed. Close this dialog and try again.';

  @override
  String get smartAlbumTermsRestoreFailed =>
      'Couldn\'t restore built-in terms. Try again.';

  @override
  String get smartAlbumTermName => 'Name';

  @override
  String get smartAlbumTermDescriptions => 'Feature descriptions';

  @override
  String get smartAlbumTermEnglishHint =>
      'Short English descriptions are recommended.';

  @override
  String smartAlbumTermDescription(int number) {
    return 'Description $number';
  }

  @override
  String get addSmartAlbumDescription => 'Add description';

  @override
  String get removeSmartAlbumDescription => 'Remove description';

  @override
  String get smartAlbumTermsLoadFailed => 'Couldn\'t load terms. Try again.';

  @override
  String get smartAlbumTermSaveFailed => 'Couldn\'t save the term. Try again.';

  @override
  String get smartAlbumTermChanged =>
      'This term has changed. Close this dialog and reopen it to edit the latest version.';

  @override
  String get smartAlbumTermInvalid =>
      'Check the name and descriptions, then try again.';

  @override
  String get smartAlbumTermFieldRequired => 'Enter a value.';

  @override
  String smartAlbumTermFieldInvalid(int limit) {
    return 'Use a single line of up to $limit characters.';
  }

  @override
  String get smartAlbumTermDescriptionDuplicate =>
      'Use a different description.';

  @override
  String get deleteSmartAlbumTermImpact =>
      'This removes the term from smart albums. Its pictures stay in your library.';
}
