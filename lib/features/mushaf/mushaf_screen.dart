import 'package:material_ui/material_ui.dart';

import '../../core/settings/app_settings.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../domain/quran/mushaf.dart';
import '../../domain/quran/quran.dart';
import '../../domain/quran/reading_tracker.dart';
import '../../l10n/app_localizations.dart';
import '../khatma/labels.dart';

/// The Madani Mushaf, page by page. Opened for a share, it marks quarters
/// read as the reader turns past them, with undo.
class MushafScreen extends StatefulWidget {
  const MushafScreen({
    super.key,
    required this.settings,
    this.initialPage,
    this.tracker,
    this.onRead,
    this.progressKey,
    this.mushaf,
  });

  final AppSettings settings;

  /// Defaults to the share's first page, else the last page read.
  final int? initialPage;

  /// The share being read, if any.
  final ReadingTracker? tracker;

  /// Saves quarters as read (true) or not read (false).
  final Future<void> Function(List<int> quarters, bool read)? onRead;

  /// Keeps the pages read and the last page seen between visits (the
  /// share's claim id).
  final String? progressKey;

  /// For tests; loaded from the app's assets otherwise.
  final Mushaf? mushaf;

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  late final int _start =
      widget.initialPage ??
      widget.tracker?.resumePage(
        widget.progressKey == null
            ? null
            : widget.settings.shareLastPage(widget.progressKey!),
      ) ??
      widget.settings.lastMushafPage;
  late final _controller = PageController(initialPage: _start - 1);
  late int _page = _start;
  Mushaf? _mushaf;
  @override
  void initState() {
    super.initState();
    final key = widget.progressKey;
    if (key != null) {
      widget.tracker?.restorePages(widget.settings.sharePages(key));
    }
    _mushaf = widget.mushaf;
    if (_mushaf == null) {
      Mushaf.load().then((m) {
        if (mounted) setState(() => _mushaf = m);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _shown(_start));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _shown(int page) {
    widget.settings.lastMushafPage = page;
    if (_page != page) setState(() => _page = page);
    final tracker = widget.tracker;
    if (tracker == null) return;
    final key = widget.progressKey;
    if (key != null && tracker.inShare(page)) {
      widget.settings.setShareLastPage(key, page);
    }
    final quarters = tracker.pageShown(page);
    _savePages();
    _report(quarters);
  }

  void _savePages() {
    final key = widget.progressKey;
    final tracker = widget.tracker;
    if (key != null && tracker != null) {
      widget.settings.setSharePages(key, tracker.readPages);
    }
  }

  String _label(AppLocalizations l10n, List<int> quarters) =>
      quarters.length == 1
      ? quarterLabel(l10n, quarters.single)
      : l10n.claimRange(
          quarterLabel(l10n, quarters.first),
          quarterLabel(l10n, quarters.last),
        );

  void _markPage() {
    final quarters = widget.tracker!.markPage(_page);
    setState(() {});
    _savePages();
    _report(quarters);
  }

  Future<void> _unmarkPage() async {
    final onRead = widget.onRead!;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final quarters = widget.tracker!.unmarkPage(_page);
    setState(() {});
    _savePages();
    if (quarters.isEmpty) return;
    try {
      await onRead(quarters, false);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorNoConnection)));
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.mushafMarkedUnread(_label(l10n, quarters))),
        ),
      );
  }

  Future<void> _report(List<int> quarters) async {
    final onRead = widget.onRead;
    if (quarters.isEmpty || onRead == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await onRead(quarters, true);
    } catch (_) {
      for (final q in quarters) {
        widget.tracker?.forget(q);
      }
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorNoConnection)));
      return;
    }
    if (mounted) setState(() {});
    final label = _label(l10n, quarters);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(l10n.mushafMarkedRead(label)),
          action: SnackBarAction(
            label: l10n.undo,
            onPressed: () {
              for (final q in quarters) {
                widget.tracker?.forget(q);
              }
              if (mounted) setState(() {});
              _savePages();
              onRead(quarters, false).ignore();
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mushaf = _mushaf;
    final tracker = widget.tracker;
    final large = widget.settings.mushafLargeText;
    final inShare =
        tracker != null && widget.onRead != null && tracker.inShare(_page);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          mushaf == null
              ? l10n.mushafTitle
              : l10n.mushafSurah(Quran.surahName(mushaf.surahAt(_page))),
        ),
        actions: [
          IconButton(
            tooltip: large ? l10n.mushafPrintedLines : l10n.mushafLargeText,
            iconSize: 30,
            icon: Icon(
              large ? Icons.menu_book_rounded : Icons.text_increase_rounded,
            ),
            onPressed: () =>
                setState(() => widget.settings.mushafLargeText = !large),
          ),
        ],
      ),
      body: SafeArea(
        child: mushaf == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: Quran.pageCount,
                      onPageChanged: (i) => _shown(i + 1),
                      itemBuilder: (context, i) => large
                          ? _LargeTextPage(mushaf: mushaf, page: i + 1)
                          : _PrintedPage(mushaf: mushaf, page: i + 1),
                    ),
                  ),
                  _PageFooter(page: _page),
                  if (inShare)
                    _PageReadBar(
                      read: tracker.isPageRead(_page),
                      lastPage: _page == tracker.lastPage,
                      shareDone: tracker.isShareRead,
                      onRead: _markPage,
                      onUndo: _unmarkPage,
                    ),
                ],
              ),
      ),
    );
  }
}

/// Under a page of the share: "I read this page", or "read ✓" with undo.
class _PageReadBar extends StatelessWidget {
  const _PageReadBar({
    required this.read,
    required this.lastPage,
    required this.shareDone,
    required this.onRead,
    required this.onUndo,
  });

  final bool read;
  final bool lastPage;
  final bool shareDone;
  final VoidCallback onRead;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final green = Colors.green.shade700;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (shareDone)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                l10n.mushafShareDone,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
            ),
          if (read)
            Row(
              children: [
                Icon(Icons.check_circle_rounded, color: green, size: 30),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.mushafPageRead,
                    style: theme.textTheme.titleMedium?.copyWith(color: green),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onUndo,
                  icon: const Icon(Icons.undo_rounded),
                  label: Text(l10n.undo),
                ),
              ],
            )
          else
            FilledButton.icon(
              onPressed: onRead,
              icon: const Icon(Icons.done_rounded),
              label: Text(
                lastPage ? l10n.mushafFinishShare : l10n.mushafMarkPage,
                style: const TextStyle(fontSize: 20),
              ),
            ),
        ],
      ),
    );
  }
}

class _PageFooter extends StatelessWidget {
  const _PageFooter({required this.page});

  final int page;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final q = Quran.quarterAtPage(page);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Text(
            l10n.juzTitle(arabicNumber(q.juz)),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Spacer(),
          Text(
            arabicNumber(page),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}

const _quranFont = 'UthmanicHafs';

/// The basmalah exactly as printed on the first line of Al-Fatihah.
String _basmalah(Mushaf m) {
  final first = m.page(1).whereType<TextLine>().first.text;
  return first.substring(0, first.indexOf(' ۝')).trim();
}

/// A page laid out line by line as printed: 15 lines, each justified to
/// the page width.
class _PrintedPage extends StatelessWidget {
  const _PrintedPage({required this.mushaf, required this.page});

  final Mushaf mushaf;
  final int page;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    final lines = mushaf.page(page);
    // The page decides its own size; the app's text size setting applies
    // to the large text view instead.
    return MediaQuery.withNoTextScaling(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth;
            final slot = box.maxHeight / (page <= 2 ? 10 : 15);
            final size = page <= 2
                ? _openingFontSize(lines, width * 0.75, slot)
                : _fontSize(width, slot);
            final style = TextStyle(
              fontFamily: _quranFont,
              fontSize: size,
              height: 1.0,
              color: color,
            );
            return Column(
              mainAxisAlignment: page <= 2
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.spaceBetween,
              children: [
                for (final line in lines)
                  SizedBox(
                    height: slot,
                    width: width,
                    child: switch (line) {
                      TextLine(:final text) => _Line(
                        text: text,
                        style: style,
                        width: page <= 2 ? width * 0.75 : width,
                      ),
                      SurahTitle(:final surah) => _SurahBox(
                        surah: surah,
                        size: size,
                      ),
                      Basmalah() => Center(
                        child: FittedBox(
                          child: Text(_basmalah(mushaf), style: style),
                        ),
                      ),
                    },
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// One font size for every page: the width of [_referenceEms] font
  /// sizes fills the line, so the text is as large on one page as on the
  /// next. The font's lines are not all the same length as printed, so a
  /// line that comes out wider than the page is narrowed, never made
  /// shorter (see [_Line]).
  static double _fontSize(double width, double slot) {
    final byWidth = width / _referenceEms;
    final bySlot = slot / 1.7;
    return byWidth < bySlot ? byWidth : bySlot;
  }
}

/// A printed line of the Madani Mushaf in [_quranFont] is mostly between 12
/// and 20 font sizes wide. Sized so that 87% of lines fit as they are and
/// the rest are narrowed by less than 20%.
const _referenceEms = 17.0;

/// Pages 1 and 2: the size at which their widest line fits.
double _openingFontSize(List<MushafLine> lines, double width, double slot) {
  const probe = 20.0;
  var widest = 1.0;
  for (final l in lines.whereType<TextLine>()) {
    final w = _measure(
      l.text,
      const TextStyle(fontFamily: _quranFont, fontSize: probe),
    ).width;
    if (w > widest) widest = w;
  }
  final byWidth = probe * width / widest;
  final bySlot = slot / 1.7;
  return byWidth < bySlot ? byWidth : bySlot;
}

Size _measure(String text, TextStyle style) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.rtl,
    maxLines: 1,
  )..layout();
  final size = tp.size;
  tp.dispose();
  return size;
}

/// One printed line, stretched to [width] by widening the spaces between
/// words, as the printed Mushaf does. Short lines (the end of a surah)
/// stay centred. A line wider than [width] is narrowed to fit, keeping the
/// height of its letters, so every line reads at the same size.
class _Line extends StatelessWidget {
  const _Line({required this.text, required this.style, required this.width});

  final String text;
  final TextStyle style;
  final double width;

  @override
  Widget build(BuildContext context) {
    final natural = _measure(text, style);
    Text line([double spacing = 0]) => Text(
      text,
      maxLines: 1,
      softWrap: false,
      textDirection: TextDirection.rtl,
      style: style.copyWith(wordSpacing: spacing),
    );
    if (natural.width > width) {
      return Center(
        child: SizedBox(
          width: width,
          height: natural.height,
          child: FittedBox(fit: BoxFit.fill, child: line()),
        ),
      );
    }
    final gaps = ' '.allMatches(text).length;
    final justify = gaps > 0 && natural.width > width * 0.55;
    return Center(child: line(justify ? (width - natural.width) / gaps : 0));
  }
}

class _SurahBox extends StatelessWidget {
  const _SurahBox({required this.surah, required this.size});

  final int surah;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        border: Border.all(color: scheme.primary, width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: FittedBox(
        child: Text(
          l10n.mushafSurah(Quran.surahName(surah)),
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.bold,
            color: scheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

/// A page as flowing text in a large font, scrolled vertically. Same page
/// breaks as the printed Mushaf, so page numbers and shares still match.
class _LargeTextPage extends StatelessWidget {
  const _LargeTextPage({required this.mushaf, required this.page});

  final Mushaf mushaf;
  final int page;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    final style = TextStyle(
      fontFamily: _quranFont,
      fontSize: 30,
      height: 2.0,
      color: color,
    );
    final blocks = <Widget>[];
    final run = <String>[];
    void flush() {
      if (run.isEmpty) return;
      blocks.add(
        Text(
          run.join(' '),
          textAlign: TextAlign.justify,
          textDirection: TextDirection.rtl,
          style: style,
        ),
      );
      run.clear();
    }

    for (final line in mushaf.page(page)) {
      switch (line) {
        case TextLine(:final text):
          run.add(text);
        case SurahTitle(:final surah):
          flush();
          blocks.add(
            SizedBox(height: 56, child: _SurahBox(surah: surah, size: 26)),
          );
        case Basmalah():
          flush();
          blocks.add(
            Text(_basmalah(mushaf), textAlign: TextAlign.center, style: style),
          );
      }
    }
    flush();
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: blocks,
    );
  }
}
