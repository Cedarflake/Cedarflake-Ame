class LibrarySynchronizationRetry {
  LibrarySynchronizationRetry({required this.tolerance, required this.now});

  final Duration tolerance;
  final DateTime Function() now;
  DateTime? _startedAt;
  int attempt = 0;

  bool admit(String code) {
    switch (code) {
      case "catalog_database_busy":
      case "catalog_database_locked":
      case "library_synchronization_start_in_progress":
      case "library_synchronization_poll_in_progress":
        break;
      default:
        return false;
    }
    // Changing transient errors still leave the same snapshot unverified.
    final observedAt = now();
    final firstFailure = _startedAt ??= observedAt;
    attempt += 1;
    return observedAt.difference(firstFailure) < tolerance;
  }

  void clear() {
    _startedAt = null;
    attempt = 0;
  }
}
