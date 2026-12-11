import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fumble/data/models/preset_page.dart';
import 'package:fumble/state/controllers/paginated_presets_controller.dart';

/// Scripted page fetcher: each call returns (or throws) the next result.
class _ScriptedPages {
  _ScriptedPages(this._results);

  final List<Object> _results;
  int calls = 0;

  Future<PresetPage<int>> call({
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
  }) async {
    final result = _results[calls++];
    if (result is PresetPage<int>) return result;
    throw result;
  }
}

PresetPage<int> _page(List<int> items, {required bool hasMore}) =>
    PresetPage<int>(items: items, lastDoc: null, hasMore: hasMore);

PaginatedPresetsController<int> _controller(
  _ScriptedPages pages, {
  void Function()? onReload,
}) => PaginatedPresetsController<int>(pages.call, onReload: onReload);

void main() {
  group('PaginatedPresetsController', () {
    test('loadInitial fills the first page', () async {
      final pages = _ScriptedPages([
        _page([1, 2, 3], hasMore: true),
      ]);
      final controller = _controller(pages);

      final future = controller.loadInitial();
      expect(controller.state.isLoading, isTrue);
      await future;

      expect(controller.state.items, [1, 2, 3]);
      expect(controller.state.isLoading, isFalse);
      expect(controller.state.hasMore, isTrue);
      expect(controller.state.pages, 1);
      expect(controller.state.hasError, isFalse);
    });

    test('an empty catalog reports isEmpty (not an error)', () async {
      final controller = _controller(
        _ScriptedPages([
          _page([], hasMore: false),
        ]),
      );
      await controller.loadInitial();

      expect(controller.state.isEmpty, isTrue);
      expect(controller.state.hasError, isFalse);
      expect(controller.state.reachedEnd, isFalse);
    });

    test('loadInitial failure surfaces an error and can be retried', () async {
      final pages = _ScriptedPages([
        Exception('boom'),
        _page([1], hasMore: false),
      ]);
      final controller = _controller(pages);

      await controller.loadInitial();
      expect(controller.state.hasError, isTrue);
      expect(controller.state.items, isEmpty);
      expect(controller.state.isLoading, isFalse);
      expect(controller.state.isEmpty, isFalse);

      await controller.loadInitial();
      expect(controller.state.hasError, isFalse);
      expect(controller.state.items, [1]);
    });

    test('loadMore appends pages until the end is reached', () async {
      final pages = _ScriptedPages([
        _page([1, 2], hasMore: true),
        _page([3, 4], hasMore: true),
        _page([5], hasMore: false),
      ]);
      final controller = _controller(pages);
      await controller.loadInitial();

      await controller.loadMore();
      expect(controller.state.items, [1, 2, 3, 4]);
      expect(controller.state.reachedEnd, isFalse);

      await controller.loadMore();
      expect(controller.state.items, [1, 2, 3, 4, 5]);
      expect(controller.state.hasMore, isFalse);
      expect(controller.state.pages, 3);
      expect(controller.state.reachedEnd, isTrue);

      // Nothing left: no further request.
      await controller.loadMore();
      expect(pages.calls, 3);
    });

    test('a single short page does not claim "reached the end"', () async {
      final controller = _controller(
        _ScriptedPages([
          _page([1, 2], hasMore: false),
        ]),
      );
      await controller.loadInitial();

      expect(controller.state.hasMore, isFalse);
      expect(controller.state.reachedEnd, isFalse);
    });

    test('concurrent loadMore calls fetch only once', () async {
      final gate = Completer<PresetPage<int>>();
      var calls = 0;
      final controller = PaginatedPresetsController<int>(({startAfter}) {
        calls++;
        return calls == 1
            ? Future.value(_page([1], hasMore: true))
            : gate.future;
      });
      await controller.loadInitial();

      final first = controller.loadMore();
      final second = controller.loadMore();
      expect(controller.state.isLoadingMore, isTrue);
      gate.complete(_page([2], hasMore: false));
      await Future.wait([first, second]);

      expect(calls, 2);
      expect(controller.state.items, [1, 2]);
    });

    test('loadMore failure keeps items; scroll calls stop, retry works', () async {
      final pages = _ScriptedPages([
        _page([1, 2], hasMore: true),
        Exception('offline'),
        _page([3], hasMore: false),
      ]);
      final controller = _controller(pages);
      await controller.loadInitial();

      await controller.loadMore();
      expect(controller.state.items, [1, 2]);
      expect(controller.state.hasError, isTrue);
      expect(controller.state.isLoadingMore, isFalse);

      // Scroll-triggered attempts must not hammer a broken connection.
      await controller.loadMore();
      expect(pages.calls, 2);

      await controller.loadMore(retry: true);
      expect(controller.state.items, [1, 2, 3]);
      expect(controller.state.hasError, isFalse);
    });

    test('refresh replaces the list and re-resolves assets', () async {
      var reloads = 0;
      final pages = _ScriptedPages([
        _page([1, 2], hasMore: true),
        _page([9], hasMore: false),
      ]);
      final controller = _controller(pages, onReload: () => reloads++);
      await controller.loadInitial();
      expect(reloads, 1);

      final ok = await controller.refresh();

      expect(ok, isTrue);
      expect(reloads, 2);
      expect(controller.state.items, [9]);
      expect(controller.state.isRefreshing, isFalse);
      expect(controller.state.pages, 1);
    });

    test('a failed refresh keeps the stale items and reports false', () async {
      final pages = _ScriptedPages([
        _page([1, 2], hasMore: false),
        Exception('offline'),
      ]);
      final controller = _controller(pages);
      await controller.loadInitial();

      final ok = await controller.refresh();

      expect(ok, isFalse);
      expect(controller.state.items, [1, 2]);
      expect(controller.state.isRefreshing, isFalse);
      expect(controller.state.hasError, isFalse);
    });

    test('retryAfterReconnect recovers a failed first load', () async {
      final pages = _ScriptedPages([
        Exception('offline'),
        _page([1, 2], hasMore: false),
      ]);
      final controller = _controller(pages);
      await controller.loadInitial();
      expect(controller.state.hasError, isTrue);

      controller.retryAfterReconnect();
      await Future<void>.delayed(Duration.zero);

      expect(controller.state.items, [1, 2]);
      expect(controller.state.hasError, isFalse);
    });

    test('retryAfterReconnect recovers a failed load-more', () async {
      final pages = _ScriptedPages([
        _page([1], hasMore: true),
        Exception('offline'),
        _page([2], hasMore: false),
      ]);
      final controller = _controller(pages);
      await controller.loadInitial();
      await controller.loadMore();
      expect(controller.state.hasError, isTrue);

      controller.retryAfterReconnect();
      await Future<void>.delayed(Duration.zero);

      expect(controller.state.items, [1, 2]);
      expect(controller.state.hasError, isFalse);
    });

    test('retryAfterReconnect does nothing when there is no error', () async {
      final pages = _ScriptedPages([
        _page([1], hasMore: true),
      ]);
      final controller = _controller(pages);
      await controller.loadInitial();

      controller.retryAfterReconnect();
      await Future<void>.delayed(Duration.zero);

      expect(pages.calls, 1);
    });
  });

  group('isPresetOfflineError', () {
    test('recognises connectivity failures only', () {
      FirebaseException error(String code) =>
          FirebaseException(plugin: 'cloud_firestore', code: code);

      expect(isPresetOfflineError(error('unavailable')), isTrue);
      expect(isPresetOfflineError(error('network-request-failed')), isTrue);
      expect(isPresetOfflineError(error('deadline-exceeded')), isTrue);
      expect(isPresetOfflineError(error('permission-denied')), isFalse);
      expect(isPresetOfflineError(Exception('other')), isFalse);
      expect(isPresetOfflineError(null), isFalse);
    });
  });
}
