import 'package:flutter/material.dart';

import 'nova_style.dart';

/// Groups word indexes into captions short enough to read at a glance, starting
/// a new one after a sentence when the current one is already half full.
List<(int start, int end)> captionPages(
  List<String> words, {
  int maxLength = 56,
}) {
  final pages = <(int, int)>[];
  var start = 0;
  var length = 0;
  for (var i = 0; i < words.length; i++) {
    final full = length + words[i].length > maxLength;
    final sentenceDone =
        i > start &&
        length > maxLength / 2 &&
        words[i - 1].contains(RegExp(r'[.!?]\W*$')) &&
        // Avoid splitting text that fits on one page.
        words.skip(start).join(' ').length > maxLength;
    if (i > start && (full || sentenceDone)) {
      pages.add((start, i));
      start = i;
      length = 0;
    }
    length += words[i].length + 1;
  }
  if (start < words.length) pages.add((start, words.length));
  return pages;
}

/// Shows what Nova is saying, a few words at a time for long text, with the
/// current word highlighted.
class NovaCaption extends StatelessWidget {
  const NovaCaption({
    super.key,
    required this.words,
    required this.pages,
    required this.wordIndex,
  });

  final List<String> words;

  /// From [captionPages].
  final List<(int start, int end)> pages;

  /// The word being mouthed, or null when she is quiet.
  final int? wordIndex;

  @override
  Widget build(BuildContext context) {
    if (pages.isEmpty) return const SizedBox.shrink();
    final current = wordIndex;
    final (start, end) = current == null
        ? pages.first
        : pages.firstWhere((page) => current < page.$2);

    Color colorOf(int index) {
      if (current == null || index < current) return NovaColors.text;
      return index == current ? NovaColors.orange : NovaColors.dimText;
    }

    return Semantics(
      container: true,
      label: words.join(' '),
      excludeSemantics: true,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: Text.rich(
          key: ValueKey(start),
          TextSpan(
            children: [
              for (var i = start; i < end; i++)
                TextSpan(
                  text: i == end - 1 ? words[i] : '${words[i]} ',
                  style: TextStyle(color: colorOf(i)),
                ),
              if (current == null && end < words.length)
                const TextSpan(text: ' …'),
            ],
          ),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: NovaColors.text,
            fontSize: 18,
            height: 1.3,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
