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
  }) : _reported = {...alreadyRead} {
    for (final q in _reported) {
      if (q >= share.first && q <= share.last) _readPages.addAll(_pagesOf(q));
    }
  }

  /// The quarters this reader is responsible for.
  final QuarterRange share;

  /// Sets where the share's first and last quarters start and end.
  final KhatmaScope scope;

  final _shown = <int>{};
  final _readPages = <int>{};

  /// Pages the reader marked as not read: turning past them again doesn't
  /// count, only the "read" button does.
  final _unmarked = <int>{};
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
    if (previous != null &&
        page == previous + 1 &&
        _inShare(previous) &&
        !_unmarked.contains(previous)) {
      _readPages.add(previous);
    }
    return _newlyRead();
  }

  /// Pages of the share read so far (to keep between visits).
  Set<int> get readPages => Set.unmodifiable(_readPages);

  /// Brings back pages read on an earlier visit. Pages that would finish a
  /// quarter the server says is unread are dropped: the server wins (the
  /// quarter was undone elsewhere).
  void restorePages(Iterable<int> pages) {
    final candidate = {..._readPages, ...pages.where(_inShare)};
    for (var q = share.first; q <= share.last; q++) {
      if (!_reported.contains(q) && _pagesOf(q).every(candidate.contains)) {
        candidate.removeAll(_pagesOf(q));
      }
    }
    _readPages
      ..clear()
      ..addAll(candidate);
  }

  bool _inShare(int page) => page >= firstPage && page <= lastPage;

  /// Whether [page] is inside the share.
  bool inShare(int page) => _inShare(page);

  /// Whether [page] counts as read.
  bool isPageRead(int page) => _readPages.contains(page);

  /// Whether every quarter of the share is read.
  bool get isShareRead => share.quarters.every(_reported.contains);

  /// Where to open: the page last seen in the share if any, else the first
  /// unread page, else the first page.
  int resumePage(int? lastSeen) {
    if (lastSeen != null && _inShare(lastSeen)) return lastSeen;
    for (var p = firstPage; p <= lastPage; p++) {
      if (!_readPages.contains(p)) return p;
    }
    return firstPage;
  }

  /// The reader pressed "I read this page". Returns quarters that became
  /// read.
  List<int> markPage(int page) {
    if (!_inShare(page)) return const [];
    _unmarked.remove(page);
    _readPages.add(page);
    return _newlyRead();
  }

  /// The reader takes back [page]. Returns quarters that were read and are
  /// now not read any more.
  List<int> unmarkPage(int page) {
    if (!_inShare(page)) return const [];
    _readPages.remove(page);
    _unmarked.add(page);
    final undone = <int>[];
    for (var q = share.first; q <= share.last; q++) {
      if (_reported.contains(q) && _pagesOf(q).contains(page)) {
        _reported.remove(q);
        undone.add(q);
      }
    }
    return undone;
  }

  Iterable<int> _pagesOf(int q) sync* {
    for (var p = scope.startPage(q); p <= scope.endPage(q); p++) {
      if (_inShare(p)) yield p;
    }
  }

  /// The reader says they finished the page on screen (the share's last
  /// page has no "next page" to turn to inside the share).
  List<int> finishedCurrentPage() {
    if (_current case final p?) return markPage(p);
    return _newlyRead();
  }

  /// Forget a quarter that was reported, e.g. after the reader pressed undo:
  /// its pages count as unread again.
  void forget(int quarter) {
    _reported.remove(quarter);
    for (final p in _pagesOf(quarter)) {
      _readPages.remove(p);
      _unmarked.add(p);
    }
  }

  List<int> _newlyRead() {
    final done = <int>[];
    for (var q = share.first; q <= share.last; q++) {
      if (_reported.contains(q)) continue;
      var all = true;
      for (final p in _pagesOf(q)) {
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
