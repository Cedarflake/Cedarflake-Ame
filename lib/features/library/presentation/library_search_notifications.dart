import "../../../app/messages/ame_message.dart";
import "../../../app/notifications/ame_notification_controller.dart";
import "../domain/library_semantic_search.dart";
import "coordination/library_search.dart";
import "library_search_strings.dart";

class LibrarySearchNotifications {
  LibrarySearchNotifications(this.notifications);
  final AmeNotificationController notifications;
  static const retryAction = "library.retrySemanticSearch";
  static const _key = "library.semanticSearch";
  Object? _failure;
  int _generation = 0;

  void setFailure(Object? error) {
    _failure = error;
    if (error == null) {
      notifications.resolve(_key);
      return;
    }
    notifications.publish(
      AmeNotificationDraft(
        title: error is LibrarySemanticIndexFailure
            ? AmeLabel.photoAnalysisPaused
            : AmeLabel.searchUnavailable,
        message: LibrarySearchStrings.failure(error),
        severity: AmeNotificationSeverity.error,
        technicalCode: error.toString(),
        dedupeKey: _key,
        actionId: retryAction,
        actionContext: "${++_generation}",
        actionLabel: error is LibrarySemanticIndexFailure
            ? AmeLabel.retryAnalysis
            : AmeLabel.retrySearch,
        isPersistent: true,
      ),
    );
  }

  bool _isCurrent(AmeNotificationEntry notification, LibrarySearch search) =>
      _failure != null &&
      identical(_failure, search.error) &&
      notification.dedupeKey == _key &&
      notifications.admitAction(notification) != null;

  Future<void> retry(
    AmeNotificationEntry notification,
    LibrarySearch search,
  ) async {
    if (_isCurrent(notification, search)) await search.retry();
  }

  Future<void> acknowledge(
    AmeNotificationEntry notification,
    LibrarySearch search,
  ) async {
    final failure = _failure;
    if (failure != null && _isCurrent(notification, search)) {
      await search.dismissFailure(failure);
    }
  }
}
