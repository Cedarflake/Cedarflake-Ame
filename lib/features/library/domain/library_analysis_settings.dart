enum LibraryAnalysisFeature {
  exact,
  similar,
  smart,
  search;

  bool get usesModel => this == smart || this == search;
}

enum LibraryAnalysisChange { enable, disable, clear }

typedef LibraryAnalysisInventory = ({int count, bool hasRecords});
typedef LibraryAnalysisEvent = ({
  LibraryAnalysisFeature feature,
  LibraryAnalysisChange change,
  int sequence,
});
