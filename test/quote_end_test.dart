import 'package:audiobook_reader/book/model.dart';
import 'package:audiobook_reader/reader/book_page.dart';
import 'package:audiobook_reader/reader/page_style.dart';
import 'package:audiobook_reader/reader/pagination.dart';
import 'package:audiobook_reader/translation/quotes.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const text = 'Тихо. Снова дождь';

  test('the end handle stops at sentence punctuation until the caret enters the next word', () {
    void check(String line, int from, int through, int expected) {
      for (var i = from; i <= through; i++) {
        expect(snapWordOffset(line, i, isStart: false), expected, reason: '$line at $i');
      }
    }

    check(text, 3, 3, 4);
    check(text, 4, 6, 5);
    check(text, 7, 7, 11);
    check('Тихо.   Снова', 4, 8, 5);
    check('Тихо.', 4, 5, 5);
    check('«Тихо». Снова', 5, 8, 7);
    check('"Ready?" Next', 6, 9, 8);
    check('(Ready!) Next', 6, 9, 8);
  });

  test('word lookup, start handles, commas and spaceless words keep their boundaries', () {
    expect(wordRangeAt(text, 5), (start: 0, end: 4));
    expect(snapWordOffset(text, 5, isStart: true), 0);
    expect(snapWordOffset(text, 6, isStart: true), 6);
    expect(snapWordOffset('Тихо, снова', 5, isStart: false), 4);
    expect(snapWordOffset('Тихо снова', 5, isStart: false), 10);
    expect(snapWordOffset('静寂。 次', 2, isStart: false), 2);
  });

  test('the fixed handle decides whether the preceding word is included, even across a crossover', () {
    QuoteSpan span(int start, int end) => QuoteSpan(startBlock: 0, startOffset: start, endBlock: 0, endOffset: end);
    for (final end in [4, 5]) {
      expect(dragQuoteHandle(span(0, end), text, 0, 6, isStart: true), (span: span(end, 11), isStart: false));
    }
    expect(dragQuoteHandle(span(6, 11), text, 0, 6, isStart: false), (span: span(6, 11), isStart: false));
    expect(dragQuoteHandle(span(6, 11), text, 0, 4, isStart: false), (span: span(0, 6), isStart: true));
    final nextBlock = dragQuoteHandle(span(0, 9), text, 1, 6, isStart: true);
    expect(nextBlock.span, const QuoteSpan(startBlock: 0, startOffset: 9, endBlock: 1, endOffset: 5));
    expect(nextBlock.isStart, isFalse);
  });

  test('a period at a soft wrap can end the extracted quote without the next word', () {
    const width = 100.0;
    const block = Block(index: 0, kind: BlockKind.paragraph, text: text);
    final book = Book(
      id: 'wrap',
      title: 'Wrap',
      author: '',
      language: 'ru',
      chapters: const [],
      blocks: const [block],
      notes: const {},
    );
    final style = PageStyle(fontSize: 16, lineHeight: 24, textScaler: TextScaler.noScaling);
    final painter = piecePainter(style, block, 0, text.length, width: width);
    addTearDown(painter.dispose);
    final page = BookPageLayout(chapter: 0, fragments: [
      PageFragment(block: 0, start: 0, end: text.length, top: 0, height: painter.height),
    ]);
    Rect glyph(int index) {
      final offset = index + (hasIndent(block, 0) ? 1 : 0);
      return painter.getBoxesForSelection(TextSelection(baseOffset: offset, extentOffset: offset + 1)).single.toRect();
    }

    String quoteAt(Offset point) {
      final hit = textOffsetAt(book: book, page: page, style: style, columnWidth: width, p: point)!;
      const initial = QuoteSpan(startBlock: 0, startOffset: 0, endBlock: 0, endOffset: 11);
      final drag = dragQuoteHandle(initial, text, hit.block, hit.offset, isStart: false);
      return extractQuoteText(book, drag.span).displayText;
    }

    final period = glyph(4);
    final next = glyph(6);
    expect(next.center.dy, greaterThan(period.center.dy));
    expect(period.right, lessThan(width));
    expect(quoteAt(period.center.translate(-period.width / 4, 0)), 'Тихо.');
    expect(quoteAt(period.center.translate(period.width / 4, 0)), 'Тихо.');
    expect(quoteAt(Offset((period.right + width) / 2, period.center.dy)), 'Тихо.');
    expect(quoteAt(next.center.translate(next.width / 4, 0)), 'Тихо. Снова');
  });
}
