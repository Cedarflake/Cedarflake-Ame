import "../domain/library_state.dart";

/// Switching destinations replaces a read. Commands on the displayed rows
/// require a settled query, and paging needs exclusive cursor ownership.
class LibraryBrowseAdmission {
  const LibraryBrowseAdmission(this._state);

  final LibraryState _state;

  bool get _hasPublishedCatalog =>
      _state.roots.any((root) => root.activeScanId != null);

  bool get _canReadCatalog {
    if (_state.isCommittedRemovalReloadPending) return false;
    return switch (_state.taskStatus) {
      LibraryStatus.choosingDirectory || LibraryStatus.removing => false,
      LibraryStatus.scanning ||
      LibraryStatus.pausing ||
      LibraryStatus.cancelling => _hasPublishedCatalog,
      LibraryStatus.refreshing =>
        _state.primaryScan?.hasUnresolvedPublication == true &&
            _hasPublishedCatalog,
      _ => true,
    };
  }

  bool get canChangeScope =>
      _canReadCatalog && _state.timeRead != LibraryTimeRead.seek;

  bool get canBrowse => canChangeScope && !_state.isRefreshingQuery;

  bool get canReadPage =>
      canBrowse &&
      !_state.isLoadingTimeAnchor &&
      !_state.isLoadingPage &&
      !_state.isLoadingPreviousPage;

  bool get canRefreshInBackground =>
      canReadPage && !_state.isLoadingVisibleRange;

  bool get canNavigateTime => canReadPage;
}
