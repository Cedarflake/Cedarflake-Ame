abstract interface class LibraryFileTemplateStore {
  Future<Map<String, String>> loadFileTemplates({required bool rename});

  Future<void> saveFileTemplates(
    Map<String, String> entries, {
    required bool rename,
  });
}
