import 'package:cloud_firestore/cloud_firestore.dart';

/// One page of a cursor-paginated preset query.
class PresetPage<T> {
  const PresetPage({
    required this.items,
    required this.lastDoc,
    required this.hasMore,
  });

  final List<T> items;

  /// Cursor for the next page (`startAfterDocument`); null when the page is empty.
  final DocumentSnapshot<Map<String, dynamic>>? lastDoc;

  /// False once a page comes back shorter than the requested limit.
  final bool hasMore;
}
