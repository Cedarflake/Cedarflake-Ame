import "package:flutter/foundation.dart";

import "../../application/library_duplicate_review_controller.dart";
import "../../application/library_similar_review_controller.dart";
import "../../domain/library_duplicate_review.dart";
import "../../domain/library_file_operations.dart";
import "../../domain/library_models.dart";
import "../../domain/library_similar_review.dart";
import "library_duplicate_cleanup_selection.dart";
import "library_duplicate_comparison.dart";

enum LibraryDuplicateView { exact, similar, ignored }

enum LibraryDuplicateKind { exact, similar }

sealed class LibraryReviewGroupEntry {
  const LibraryReviewGroupEntry();
  LibraryAsset get representative;
  LibraryCleanupGroup get cleanupKey;
}

class LibraryExactGroupEntry extends LibraryReviewGroupEntry {
  const LibraryExactGroupEntry(this.group);
  final LibraryDuplicateReviewGroup group;
  @override
  LibraryAsset get representative => group.representative;
  @override
  LibraryCleanupGroup get cleanupKey =>
      LibraryExactCleanupGroup(group.group.digest, group.group.byteLength);
}

class LibrarySimilarGroupEntry extends LibraryReviewGroupEntry {
  const LibrarySimilarGroupEntry(this.group);
  final LibrarySimilarGroup group;
  @override
  LibraryAsset get representative => group.representative;
  @override
  LibraryCleanupGroup get cleanupKey => LibrarySimilarCleanupGroup(group.id);
}

class LibraryDuplicateWorkspace extends ChangeNotifier {
  LibraryDuplicateWorkspace({required this.exact, required this.similar}) {
    exact.addListener(_reviewChanged);
    similar.addListener(_reviewChanged);
    cleanupSelection.addListener(notifyListeners);
  }
  final LibraryDuplicateReviewController exact;
  final LibrarySimilarReviewController similar;
  final cleanupSelection = LibraryDuplicateCleanupSelection();
  LibraryDuplicateView view = LibraryDuplicateView.exact;
  LibraryDuplicateKind? memberKind;
  final _comparison = LibraryDuplicateComparison();
  List<LibraryAsset> get comparison => _comparison.assets;
  bool get canOpenComparison => !loadFailed && _comparison.hasPair;
  bool get hasMembers => memberKind != null;
  bool get isSimilar => memberKind == LibraryDuplicateKind.similar;
  bool get saving => exact.saving || similar.choices.saving;
  bool get canToggleIgnored =>
      hasMembers &&
      !saving &&
      (isSimilar ? similar.canWrite : !loading && !loadFailed);
  bool get saveFailed =>
      isSimilar ? similar.choices.error != null : exact.saveFailed;
  bool get loading => switch (memberKind) {
    LibraryDuplicateKind.exact => exact.loading,
    LibraryDuplicateKind.similar => similar.loading,
    null => switch (view) {
      LibraryDuplicateView.exact => exact.groupWindow.loading,
      LibraryDuplicateView.similar => similar.groupWindow.loading,
      LibraryDuplicateView.ignored =>
        exact.groupWindow.loading || similar.groupWindow.loading,
    },
  };
  bool get loadFailed => switch (memberKind) {
    LibraryDuplicateKind.exact => exact.loadFailed,
    LibraryDuplicateKind.similar => similar.loadFailed,
    null => switch (view) {
      LibraryDuplicateView.exact => exact.groupWindow.failed,
      LibraryDuplicateView.similar => similar.groupWindow.failed,
      LibraryDuplicateView.ignored =>
        exact.groupWindow.failed || similar.groupWindow.failed,
    },
  };
  int get groupCount => switch (view) {
    LibraryDuplicateView.exact => exact.groupWindow.total,
    LibraryDuplicateView.similar => similar.groupWindow.total,
    LibraryDuplicateView.ignored =>
      exact.groupWindow.total + similar.groupWindow.total,
  };
  int get itemCount => switch (memberKind) {
    LibraryDuplicateKind.exact => exact.itemCount,
    LibraryDuplicateKind.similar => similar.itemCount,
    null => groupCount,
  };
  bool get hasLoadedContent => switch (memberKind) {
    LibraryDuplicateKind.exact => exact.memberWindow.cachedItemCount > 0,
    LibraryDuplicateKind.similar => similar.memberWindow.cachedItemCount > 0,
    null => switch (view) {
      LibraryDuplicateView.exact => exact.groupWindow.cachedItemCount > 0,
      LibraryDuplicateView.similar => similar.groupWindow.cachedItemCount > 0,
      LibraryDuplicateView.ignored =>
        exact.groupWindow.cachedItemCount > 0 ||
            similar.groupWindow.cachedItemCount > 0,
    },
  };
  bool get ignored =>
      isSimilar ? similar.decision.ignored : exact.decision.ignored;
  LibraryAsset? get representative => switch (memberKind) {
    LibraryDuplicateKind.exact => exact.selected?.representative,
    LibraryDuplicateKind.similar => similar.selected?.representative,
    null => null,
  };
  String get pageKey => switch (memberKind) {
    LibraryDuplicateKind.exact => exact.pageKey,
    LibraryDuplicateKind.similar => similar.pageKey,
    null => "review-${view.name}-${similar.effectiveDegree.name}",
  };

  LibraryReviewGroupEntry? groupAt(int index) {
    if (view == LibraryDuplicateView.similar ||
        (view == LibraryDuplicateView.ignored &&
            index >= exact.groupWindow.total)) {
      final offset = view == LibraryDuplicateView.ignored
          ? exact.groupWindow.total
          : 0;
      final group = similar.groupWindow.itemAt(index - offset);
      return group == null ? null : LibrarySimilarGroupEntry(group);
    }
    final group = exact.groupWindow.itemAt(index);
    return group == null ? null : LibraryExactGroupEntry(group);
  }

  LibraryAsset? assetAt(int index) => switch (memberKind) {
    LibraryDuplicateKind.exact => exact.memberWindow.itemAt(index)?.asset,
    LibraryDuplicateKind.similar => similar.memberWindow.itemAt(index)?.asset,
    null => groupAt(index)?.representative,
  };

  Future<void> showView(
    LibraryDuplicateView next, {
    LibrarySimilarityDegree? degree,
  }) async {
    if (next != view || (degree != null && degree != similar.degree)) {
      cleanupSelection.clear();
    }
    view = next;
    memberKind = null;
    _comparison.clear();
    exact.memberWindow.cancelRead();
    similar.memberWindow.cancelRead();
    notifyListeners();
    await Future.wait([
      if (next != LibraryDuplicateView.similar)
        exact.showGroups(ignoredGroups: next == LibraryDuplicateView.ignored),
      if (next != LibraryDuplicateView.exact)
        similar.showGroups(
          ignoredGroups: next == LibraryDuplicateView.ignored,
          degree: degree,
        ),
    ]);
  }

  Future<void> openGroup(LibraryReviewGroupEntry entry) {
    _comparison.clear();
    switch (entry) {
      case LibraryExactGroupEntry(:final group):
        memberKind = LibraryDuplicateKind.exact;
        return exact.showGroup(group);
      case LibrarySimilarGroupEntry(:final group):
        memberKind = LibraryDuplicateKind.similar;
        return similar.showGroup(group);
    }
  }

  Future<void> ensureRange(int first, int end) async {
    if (memberKind == LibraryDuplicateKind.exact) {
      return exact.ensureRange(first, end);
    }
    if (memberKind == LibraryDuplicateKind.similar) {
      return similar.ensureRange(first, end);
    }
    final offset = view == LibraryDuplicateView.ignored
        ? exact.groupWindow.total
        : 0;
    await Future.wait([
      if (view != LibraryDuplicateView.similar &&
          first < exact.groupWindow.total)
        exact.groupWindow.ensureRange(
          first,
          end.clamp(0, exact.groupWindow.total),
        ),
      if (view != LibraryDuplicateView.exact && end > offset)
        similar.groupWindow.ensureRange(
          (first - offset).clamp(0, end),
          end - offset,
        ),
    ]);
  }

  Future<void> refresh() async {
    if (memberKind == LibraryDuplicateKind.exact) return exact.refresh();
    if (memberKind == LibraryDuplicateKind.similar) return similar.refresh();
    await Future.wait([
      if (view != LibraryDuplicateView.similar) exact.groupWindow.refresh(),
      if (view != LibraryDuplicateView.exact) similar.groupWindow.refresh(),
    ]);
  }

  Future<void> catalogChanged() async {
    if (hasMembers) {
      if (isSimilar) {
        await similar.catalogChanged();
      } else {
        await exact.catalogChanged();
      }
    } else {
      await Future.wait([
        if (view != LibraryDuplicateView.similar) exact.catalogChanged(),
        if (view != LibraryDuplicateView.exact) similar.catalogChanged(),
      ]);
    }
  }

  void _reviewChanged() {
    if (!_comparison.isEmpty && hasMembers && !loading && !loadFailed) {
      final assets = isSimilar
          ? similar.memberWindow.loadedItems.map((member) => member.asset)
          : exact.memberWindow.loadedItems.map((member) => member.asset);
      _comparison.reconcile(assets, total: itemCount);
    }
    notifyListeners();
  }

  bool isCompared(LibraryAsset asset) => _comparison.contains(asset);
  bool canCompare(LibraryAsset asset) => _comparison.canToggle(asset);
  void toggleComparison(LibraryAsset asset) {
    _comparison.toggle(asset);
    notifyListeners();
  }

  @override
  void dispose() {
    cleanupSelection.dispose();
    exact.dispose();
    similar.dispose();
    super.dispose();
  }
}
