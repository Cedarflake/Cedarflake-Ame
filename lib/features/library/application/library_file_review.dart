import "../domain/library_file_operations.dart";

/// Projects the action and its frozen selection into the permitted review options.
class LibraryFileReview {
  const LibraryFileReview(this.action, this.files, this.rule);

  final LibraryFileAction action;
  final int files;
  final LibraryFileOrganizationRule rule;

  bool get isRename => action == LibraryFileAction.rename;
  bool get batchRename => isRename && files > 1;
  bool get isDeletion =>
      action == LibraryFileAction.recycle ||
      action == LibraryFileAction.deletePermanently;
  bool get isTransfer =>
      action == LibraryFileAction.copy || action == LibraryFileAction.move;
  bool get isMetadata =>
      action == LibraryFileAction.editMetadata ||
      action == LibraryFileAction.removePrivateMetadata;
  bool get usesTemplate =>
      batchRename ||
      (isTransfer && rule == LibraryFileOrganizationRule.template);

  LibraryFileCommand? command({
    required String? directory,
    required String name,
    required String? reviewedTemplate,
    required LibraryMetadataEdit? metadataEdit,
    required bool updateOriginal,
    required bool permanent,
  }) {
    if (files <= 0) return null;
    if (usesTemplate &&
        (reviewedTemplate == null || reviewedTemplate.isEmpty)) {
      return null;
    }
    if ((isTransfer || (isMetadata && !updateOriginal)) &&
        (directory == null || directory.isEmpty)) {
      return null;
    }
    switch (action) {
      case LibraryFileAction.recycle || LibraryFileAction.deletePermanently:
        return LibraryFileCommand(
          permanent
              ? LibraryFileAction.deletePermanently
              : LibraryFileAction.recycle,
        );
      case LibraryFileAction.rename:
        if (!batchRename && name.trim().isEmpty) return null;
        return LibraryFileCommand(
          action,
          name: batchRename ? null : name.trim(),
          template: batchRename ? reviewedTemplate : null,
          rule: batchRename
              ? LibraryFileOrganizationRule.template
              : LibraryFileOrganizationRule.direct,
        );
      case LibraryFileAction.copy || LibraryFileAction.move:
        return LibraryFileCommand(
          action,
          directory: directory,
          rule: rule,
          template: usesTemplate ? reviewedTemplate : null,
        );
      case LibraryFileAction.editMetadata ||
          LibraryFileAction.removePrivateMetadata:
        final edit = action == LibraryFileAction.removePrivateMetadata
            ? const LibraryMetadataEdit.removePrivate()
            : metadataEdit;
        if (edit == null ||
            (action == LibraryFileAction.editMetadata && edit.stripPrivate)) {
          return null;
        }
        return LibraryFileCommand(
          action,
          directory: updateOriginal ? null : directory,
          updateOriginal: updateOriginal,
          metadataEdit: edit,
        );
    }
  }
}
