import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wow_clone/core/puzzle/crossword_generator.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';
import 'package:wow_clone/core/widgets/wonder_backdrop.dart';
import 'package:wow_clone/data/models/word_entry.dart';
import 'package:wow_clone/features/game/game_screen.dart';
import 'package:wow_clone/state/providers.dart';

/// Matches a [WordMeta] entry against plain text or simple wildcards:
/// - `*` matches any sequence of characters (e.g. `w*`, `*ed`, `*ar*`)
/// - `?` matches any single character (e.g. `c?re`)
/// When no wildcards are present, performs substring search across word,
/// meaning, and synonyms.
bool matchesDictionaryQuery(WordMeta meta, String rawQuery) {
  final query = rawQuery.trim().toUpperCase();
  if (query.isEmpty) return true;

  if (query.contains('*') || query.contains('?')) {
    final buffer = StringBuffer('^');
    for (var i = 0; i < query.length; i++) {
      final ch = query[i];
      if (ch == '*') {
        buffer.write('.*');
      } else if (ch == '?') {
        buffer.write('.');
      } else {
        buffer.write(RegExp.escape(ch));
      }
    }
    buffer.write(r'$');
    try {
      return RegExp(buffer.toString()).hasMatch(meta.word.toUpperCase());
    } catch (_) {
      return meta.word.toUpperCase().contains(query);
    }
  }

  return meta.word.toUpperCase().contains(query) ||
      meta.meaning.toUpperCase().contains(query) ||
      meta.synonyms.any((s) => s.toUpperCase().contains(query));
}

class DictionaryScreen extends ConsumerStatefulWidget {
  const DictionaryScreen({super.key});

  @override
  ConsumerState<DictionaryScreen> createState() => _DictionaryScreenState();
}

sealed class _DictRow {
  const _DictRow();
}

class _SectionHeaderRow extends _DictRow {
  const _SectionHeaderRow(this.letter, this.count);
  final String letter;
  final int count;
}

class _WordCardRow extends _DictRow {
  const _WordCardRow(this.meta);
  final WordMeta meta;
}

class _DictionaryScreenState extends ConsumerState<DictionaryScreen> {
  static const double _headerHeight = 32.0;
  static const double _collapsedCardHeight = 68.0;
  static const double _rowGap = 8.0;
  static const List<String> _alphabet = [
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M',
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  String _query = '';
  final Set<String> _expandedWords = {};

  // Active A–Z fast-scroll scrubber state
  String? _scrubLetter;
  int _scrubCount = 0;
  double _scrubYFraction = 0.5;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  List<(_DictRow, double)> _buildRowsWithOffsets(
    List<WordMeta> sortedEntries,
  ) {
    final result = <(_DictRow, double)>[];
    var offset = 0.0;

    final grouped = <String, List<WordMeta>>{};
    for (final meta in sortedEntries) {
      if (meta.word.isEmpty) continue;
      final first = meta.word[0].toUpperCase();
      grouped.putIfAbsent(first, () => <WordMeta>[]).add(meta);
    }

    final keys = grouped.keys.toList()..sort();
    for (final letter in keys) {
      final words = grouped[letter]!;
      result.add((_SectionHeaderRow(letter, words.length), offset));
      offset += _headerHeight + _rowGap;

      for (final w in words) {
        result.add((_WordCardRow(w), offset));
        offset += _collapsedCardHeight + _rowGap;
      }
    }
    return result;
  }

  void _handleScrub({
    required double localY,
    required double railHeight,
    required Map<String, double> letterOffsets,
    required Map<String, int> letterCounts,
    required bool hapticsEnabled,
  }) {
    if (railHeight <= 0 || letterOffsets.isEmpty) return;
    final clampedFraction = (localY / railHeight).clamp(0.0, 0.999);
    final rawIdx = (clampedFraction * _alphabet.length).floor();
    final letter = _alphabet[rawIdx.clamp(0, _alphabet.length - 1)];

    // Snap to closest available letter if the exact letter has no words.
    String? target = letterOffsets.containsKey(letter) ? letter : null;
    if (target == null) {
      var bestDist = 999;
      for (final key in letterOffsets.keys) {
        final keyIdx = _alphabet.indexOf(key);
        if (keyIdx == -1) continue;
        final dist = (keyIdx - rawIdx).abs();
        if (dist < bestDist) {
          bestDist = dist;
          target = key;
        }
      }
    }
    if (target == null) return;

    final changed = _scrubLetter != target;
    setState(() {
      if (_expandedWords.isNotEmpty) {
        _expandedWords.clear();
      }
      _scrubLetter = target;
      _scrubCount = letterCounts[target] ?? 0;
      _scrubYFraction = clampedFraction;
    });

    if (changed) {
      ref.read(hapticsServiceProvider).letterTick(enabled: hapticsEnabled);
    }

    final desiredOffset = letterOffsets[target]!;
    if (_scrollCtrl.hasClients) {
      final maxExtent = _scrollCtrl.position.maxScrollExtent;
      _scrollCtrl.jumpTo(min(desiredOffset, maxExtent));
    }
  }

  void _endScrub() {
    if (_scrubLetter == null) return;
    setState(() => _scrubLetter = null);
  }

  @override
  Widget build(BuildContext context) {
    final contentAsync = ref.watch(gameContentProvider);
    final progress = ref.watch(progressProvider);

    final palette = contentAsync.maybeWhen(
      data: (content) => resolveCurrentLevel(content, progress).palette,
      orElse: () => WonderPalette.defaultDaily,
    );

    final contentValue = contentAsync.value;
    final canPractice =
        contentValue != null && progress.learnedWords.length >= 3;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayForBackground(
        topColor: palette.bgTop,
        bottomColor: palette.bgBottom,
      ),
      child: Scaffold(
        floatingActionButton: canPractice
            ? FloatingActionButton(
                tooltip: 'Practice from dictionary',
                shape: const CircleBorder(),
                backgroundColor: AppTheme.coinGold,
                foregroundColor: AppTheme.inkDark,
                elevation: 4,
                onPressed: () async {
                  final generated = CrosswordGenerator.generateFromCandidates(
                    candidateSeeds: progress.learnedWords.toList(),
                    dictionary: contentValue.buildFullDictionary(),
                    idPrefix: 'dict',
                    title: 'Dictionary Practice',
                    wonderId: 'dictionary_practice',
                    wonderTitle: 'Dictionary Practice',
                    palette: palette,
                    avoidSeeds: progress.recentReplayLevelIds
                        .where((id) => id.startsWith('dict_'))
                        .map((id) => id.replaceFirst('dict_', ''))
                        .toList(),
                  );
                  if (!context.mounted) return;
                  if (generated == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Discover a few more words to generate a practice puzzle!',
                        ),
                      ),
                    );
                    return;
                  }
                  await ref
                      .read(progressProvider.notifier)
                      .recordRecentReplay(generated.id);
                  if (!context.mounted) return;
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => GameScreen(
                        level: generated,
                        isPractice: true,
                      ),
                    ),
                  );
                },
                child: const Icon(Icons.extension_rounded, size: 26),
              )
            : null,
        body: WonderBackdrop(
          palette: palette,
          child: DecoratedBox(
            // Gentle veil so definitions stay ultra-readable while keeping the
            // Wonder gradient & silhouette unmistakably part of the same game.
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // Custom game-matched header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(
                      children: [
                        Material(
                          color: Colors.white.withValues(alpha: 0.90),
                          shape: const CircleBorder(),
                          child: IconButton(
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: AppTheme.inkDark,
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Dictionary',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: AppTheme.inkDark,
                                ),
                              ),
                              Text(
                                '${progress.learnedWords.length} word${progress.learnedWords.length == 1 ? '' : 's'} discovered',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: palette.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.90),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_stories_rounded,
                                size: 15,
                                color: palette.primary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '${progress.learnedWords.length}',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.inkDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Frosted wildcard search bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: palette.primary.withValues(alpha: 0.22),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() {
                          _query = v;
                          _expandedWords.clear();
                        }),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppTheme.inkDark,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search words...',
                          hintStyle: const TextStyle(
                            fontSize: 13.5,
                            color: AppTheme.inkMuted,
                            fontWeight: FontWeight.w500,
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: palette.primary,
                          ),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.clear_rounded,
                                    color: AppTheme.inkMuted,
                                  ),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {
                                      _query = '';
                                      _expandedWords.clear();
                                    });
                                  },
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Main list + contacts-style A–Z scrubber rail + bubble
                  Expanded(
                    child: contentAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (err, _) => Center(child: Text('Error: $err')),
                      data: (content) {
                        final entries = <WordMeta>[];
                        for (final word in progress.learnedWords) {
                          final meta = content.findMeta(word);
                          if (meta != null &&
                              matchesDictionaryQuery(meta, _query)) {
                            entries.add(meta);
                          }
                        }
                        entries.sort((a, b) => a.word.compareTo(b.word));

                        if (entries.isEmpty) {
                          return Center(
                            child: Container(
                              margin: const EdgeInsets.all(28),
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.90),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.menu_book_rounded,
                                    size: 46,
                                    color: palette.primary.withValues(alpha: 0.55),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    progress.learnedWords.isEmpty
                                        ? 'Solve crossword or bonus words to build your dictionary!'
                                        : 'No learned words match "$_query".',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      color: AppTheme.inkDark,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final rowsWithOffsets = _buildRowsWithOffsets(entries);
                        final letterOffsets = <String, double>{};
                        final letterCounts = <String, int>{};
                        for (final pair in rowsWithOffsets) {
                          final row = pair.$1;
                          if (row is _SectionHeaderRow) {
                            letterOffsets[row.letter] = pair.$2;
                            letterCounts[row.letter] = row.count;
                          }
                        }

                        final showRail =
                            _query.trim().isEmpty && letterOffsets.length >= 2;

                        return Stack(
                          children: [
                            ListView.builder(
                              controller: _scrollCtrl,
                              padding: EdgeInsets.fromLTRB(
                                16,
                                0,
                                16,
                                canPractice ? 96 : 24,
                              ),
                              itemCount: rowsWithOffsets.length,
                              itemBuilder: (context, index) {
                                final row = rowsWithOffsets[index].$1;
                                if (row is _SectionHeaderRow) {
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: _rowGap),
                                    child: SizedBox(
                                      height: _headerHeight,
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: palette.primary
                                                  .withValues(alpha: 0.88),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              row.letter,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w900,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Divider(
                                              color: Colors.white
                                                  .withValues(alpha: 0.45),
                                              thickness: 1,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '${row.count}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: palette.accent,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }

                                final wordRow = row as _WordCardRow;
                                final meta = wordRow.meta;
                                final isExpanded =
                                    _expandedWords.contains(meta.word);

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: _rowGap),
                                  child: _CompactWordCard(
                                    meta: meta,
                                    palette: palette,
                                    expanded: isExpanded,
                                    collapsedHeight: _collapsedCardHeight,
                                    onTap: () {
                                      setState(() {
                                        if (isExpanded) {
                                          _expandedWords.remove(meta.word);
                                        } else {
                                          _expandedWords.add(meta.word);
                                        }
                                      });
                                    },
                                  ),
                                );
                              },
                            ),

                            // Hidden right-edge scrubber zone (no visible A–Z ladder).
                            // Dragging near the right edge reveals the floating letter bubble.
                            if (showRail)
                              Positioned(
                                right: 0,
                                top: 6,
                                bottom: canPractice ? 86 : 16,
                                width: 32,
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    final railH = constraints.maxHeight;
                                    return GestureDetector(
                                      behavior: HitTestBehavior.translucent,
                                      onVerticalDragStart: (d) => _handleScrub(
                                        localY: d.localPosition.dy,
                                        railHeight: railH,
                                        letterOffsets: letterOffsets,
                                        letterCounts: letterCounts,
                                        hapticsEnabled: progress.hapticsEnabled,
                                      ),
                                      onVerticalDragUpdate: (d) => _handleScrub(
                                        localY: d.localPosition.dy,
                                        railHeight: railH,
                                        letterOffsets: letterOffsets,
                                        letterCounts: letterCounts,
                                        hapticsEnabled: progress.hapticsEnabled,
                                      ),
                                      onVerticalDragEnd: (_) => _endScrub(),
                                      onVerticalDragCancel: _endScrub,
                                      child: Align(
                                        alignment: Alignment(
                                          0.4,
                                          (_scrubYFraction * 1.9 - 0.95)
                                              .clamp(-0.95, 0.95),
                                        ),
                                        child: AnimatedOpacity(
                                          duration:
                                              const Duration(milliseconds: 140),
                                          opacity:
                                              _scrubLetter != null ? 1.0 : 0.0,
                                          child: Container(
                                            width: 5,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: palette.primary,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),

                            // Big floating preview bubble while dragging the A–Z rail
                            if (_scrubLetter != null)
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: Align(
                                    alignment: Alignment(
                                      0.58,
                                      (_scrubYFraction * 1.65 - 0.82)
                                          .clamp(-0.85, 0.85),
                                    ),
                                    child: Container(
                                      width: 72,
                                      height: 72,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: palette.primary,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 3,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.24),
                                            blurRadius: 16,
                                            offset: const Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            _scrubLetter!,
                                            style: const TextStyle(
                                              fontSize: 28,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                              height: 1.0,
                                            ),
                                          ),
                                          Text(
                                            '$_scrubCount',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white
                                                  .withValues(alpha: 0.85),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactWordCard extends StatelessWidget {
  const _CompactWordCard({
    required this.meta,
    required this.palette,
    required this.expanded,
    required this.collapsedHeight,
    required this.onTap,
  });

  final WordMeta meta;
  final WonderPalette palette;
  final bool expanded;
  final double collapsedHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasExtra = meta.synonyms.isNotEmpty ||
        meta.antonyms.isNotEmpty ||
        meta.example.isNotEmpty ||
        meta.meaning.length > 44;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Container(
          constraints: BoxConstraints(minHeight: collapsedHeight),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: expanded ? 0.96 : 0.89),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: expanded
                  ? palette.primary.withValues(alpha: 0.45)
                  : Colors.white.withValues(alpha: 0.85),
              width: expanded ? 1.3 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: expanded ? 0.10 : 0.05),
                blurRadius: expanded ? 12 : 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      meta.word,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: palette.accent,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  if (hasExtra)
                    Icon(
                      expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 20,
                      color: AppTheme.inkMuted,
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                meta.meaning,
                maxLines: expanded ? null : 1,
                overflow:
                    expanded ? TextOverflow.visible : TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.inkDark,
                  height: 1.35,
                ),
              ),
              if (expanded) ...[
                if (meta.synonyms.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _DictDetailRow(
                    badge: 'SYN',
                    color: AppTheme.successTeal,
                    text: meta.synonyms.join(', '),
                  ),
                ],
                if (meta.antonyms.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _DictDetailRow(
                    badge: 'ANT',
                    color: AppTheme.errorCoral,
                    text: meta.antonyms.join(', '),
                  ),
                ],
                if (meta.example.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _DictDetailRow(
                    badge: 'EX',
                    color: AppTheme.coinGoldDark,
                    text: meta.example.replaceAll(
                      '____',
                      meta.word.toLowerCase(),
                    ),
                    italic: true,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DictDetailRow extends StatelessWidget {
  const _DictDetailRow({
    required this.badge,
    required this.color,
    required this.text,
    this.italic = false,
  });

  final String badge;
  final Color color;
  final String text;
  final bool italic;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          margin: const EdgeInsets.only(top: 1, right: 8),
          padding: const EdgeInsets.symmetric(vertical: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: color.withValues(alpha: 0.35),
              width: 0.8,
            ),
          ),
          child: Text(
            badge,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: color,
              letterSpacing: 0.3,
            ),
          ),
        ),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              color: AppTheme.inkDark,
              fontStyle: italic ? FontStyle.italic : FontStyle.normal,
              height: 1.32,
            ),
          ),
        ),
      ],
    );
  }
}
