import '../khatma/khatma_scope.dart';
import '../khatma/quarter_range.dart';

/// Works out which quarters of a share were read while turning Mushaf pages.
///
/// A page counts as read once the reader moves on to the next page (or
/// says they finished the last one). A quarter counts as read when every
/// page it touches has been read. Jumping straight to a page doesn't read
/// the pages skipped over.
class ReadingTracker {
  ReadingTracker(
    this.share, {
    Set<int> alreadyRead = const {},
    this.scope = KhatmaScope.quran,
  }) : _reported = {...alreadyRead};

  /// The quarters this reader is responsible for.
  final QuarterRange share;

  /// Sets where the share's first and last quarters start and end.
  final KhatmaScope scope;

  final _shown = <int>{};
  final _readPages = <int>{};
  final Set<int> _reported;
  int? _current;

  /// First page of the share: where the Mushaf opens.
  int get firstPage => scope.startPage(share.first);

  /// Last page of the share.
  int get lastPage => scope.endPage(share.last);

  /// Call whenever [page] comes on screen. Returns quarters of the share
  /// that became read because of it.
  List<int> pageShown(int page) {
    final previous = _current;
    _current = page;
    _shown.add(page);
    if (previous != null && page == previous + 1) _readPages.add(previous);
    return _newlyRead();
  }

  /// The reader says they finished the page on screen (the share's last
  /// page has no "next page" to turn to inside the share).
  List<int> finishedCurrentPage() {
    if (_current case final p?) _readPages.add(p);
    return _newlyRead();
  }

  /// Forget a quarter that was reported, e.g. after the reader pressed undo.
  void forget(int quarter) => _reported.remove(quarter);

  List<int> _newlyRead() {
    final done = <int>[];
    for (var q = share.first; q <= share.last; q++) {
      if (_reported.contains(q)) continue;
      var all = true;
      for (var p = scope.startPage(q); p <= scope.endPage(q); p++) {
        if (!_readPages.contains(p)) {
          all = false;
          break;
        }
      }
      if (all) {
        _reported.add(q);
        done.add(q);
      }
    }
    return done;
  }
}
