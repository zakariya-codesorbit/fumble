import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fumble/data/models/preset_page.dart';

/// True when [error] means Firebase could not be reached (as opposed to a
/// permissions or data problem), so the UI can say "you're offline".
bool isPresetOfflineError(Object? error) {
  if (error is FirebaseException) {
    return error.code == 'unavailable' ||
        error.code == 'network-request-failed' ||
        error.code == 'deadline-exceeded';
  }
  return false;
}

class PaginatedPresetsState<T> {
  const PaginatedPresetsState({
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isRefreshing = false,
    this.hasMore = true,
    this.error,
    this.lastDoc,
    this.pages = 0,
  });

  final List<T> items;
  final bool isLoading;
  final bool isLoadingMore;
  final bool isRefreshing;
  final bool hasMore;
  final Object? error;
  final DocumentSnapshot<Map<String, dynamic>>? lastDoc;

  /// Pages fetched so far (1 after the first load).
  final int pages;

  bool get hasError => error != null;
  bool get isEmpty => !isLoading && !hasError && items.isEmpty;

  /// The user paged through the whole catalog (a single short page needs no
  /// "that's everything" footer).
  bool get reachedEnd => !hasMore && pages > 1;

  PaginatedPresetsState<T> copyWith({
    List<T>? items,
    bool? isLoading,
    bool? isLoadingMore,
    bool? isRefreshing,
    bool? hasMore,
    Object? error,
    DocumentSnapshot<Map<String, dynamic>>? lastDoc,
    int? pages,
    bool clearError = false,
    bool clearLastDoc = false,
  }) {
    return PaginatedPresetsState<T>(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      hasMore: hasMore ?? this.hasMore,
      error: clearError ? null : (error ?? this.error),
      lastDoc: clearLastDoc ? null : (lastDoc ?? this.lastDoc),
      pages: pages ?? this.pages,
    );
  }
}

typedef PresetPageFetcher<T> = Future<PresetPage<T>> Function({
  DocumentSnapshot<Map<String, dynamic>>? startAfter,
});

/// Cursor-paginated preset list: first page, pull-to-refresh, load more.
class PaginatedPresetsController<T>
    extends StateNotifier<PaginatedPresetsState<T>> {
  PaginatedPresetsController(this._fetchPage, {this.onReload})
    : super(const PaginatedPresetsState());

  final PresetPageFetcher<T> _fetchPage;

  /// Runs before the list is fetched from the start (first load, retry,
  /// pull-to-refresh) so cached asset URLs are re-resolved.
  final VoidCallback? onReload;

  var _loadMoreQueued = false;

  Future<void> loadInitial() async {
    if (state.isLoading) return;
    onReload?.call();
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      items: const [],
      hasMore: true,
      clearLastDoc: true,
    );
    try {
      final page = await _fetchPage();
      if (!mounted) return;
      state = PaginatedPresetsState<T>(
        items: page.items,
        lastDoc: page.lastDoc,
        hasMore: page.hasMore,
        pages: 1,
      );
    } catch (e, st) {
      debugPrint('PaginatedPresetsController.loadInitial failed: $e\n$st');
      if (!mounted) return;
      state = state.copyWith(isLoading: false, error: e);
    }
  }

  /// Pull-to-refresh. Keeps the current items on screen while loading and
  /// when it fails (stale data beats an empty screen). Returns false on failure
  /// so the caller can tell the user.
  Future<bool> refresh() async {
    if (state.isRefreshing || state.isLoading) return true;
    onReload?.call();
    state = state.copyWith(isRefreshing: true, clearError: true);
    try {
      final page = await _fetchPage();
      if (!mounted) return true;
      state = PaginatedPresetsState<T>(
        items: page.items,
        lastDoc: page.lastDoc,
        hasMore: page.hasMore,
        pages: 1,
      );
      return true;
    } catch (e, st) {
      debugPrint('PaginatedPresetsController.refresh failed: $e\n$st');
      if (!mounted) return false;
      state = state.copyWith(isRefreshing: false);
      return false;
    }
  }

  /// Scroll-triggered calls stop after a failure so a broken connection is not
  /// hammered; the footer's retry button passes [retry] to try again.
  Future<void> loadMore({bool retry = false}) async {
    if (!state.hasMore ||
        state.isLoading ||
        state.isLoadingMore ||
        state.isRefreshing ||
        (state.hasError && !retry)) {
      return;
    }
    if (_loadMoreQueued) return;
    _loadMoreQueued = true;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final page = await _fetchPage(startAfter: state.lastDoc);
      if (!mounted) return;
      state = state.copyWith(
        items: [...state.items, ...page.items],
        lastDoc: page.lastDoc ?? state.lastDoc,
        hasMore: page.hasMore,
        isLoadingMore: false,
        pages: state.pages + 1,
      );
    } catch (e, st) {
      debugPrint('PaginatedPresetsController.loadMore failed: $e\n$st');
      if (!mounted) return;
      state = state.copyWith(isLoadingMore: false, error: e);
    } finally {
      _loadMoreQueued = false;
    }
  }

  /// Called when connectivity returns: recovers whichever request failed.
  void retryAfterReconnect() {
    if (!state.hasError ||
        state.isLoading ||
        state.isLoadingMore ||
        state.isRefreshing) {
      return;
    }
    if (state.items.isEmpty) {
      loadInitial();
    } else {
      loadMore(retry: true);
    }
  }
}
