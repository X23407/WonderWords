import 'dart:math';

import 'package:flutter/material.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';

class LetterWheel extends StatefulWidget {
  const LetterWheel({
    super.key,
    required this.letters,
    required this.palette,
    required this.shuffleNonce,
    required this.onWordChanged,
    required this.onWordSubmitted,
    required this.onLetterTick,
    required this.onShuffle,
  });

  final List<String> letters;
  final WonderPalette palette;
  final int shuffleNonce;
  final ValueChanged<String> onWordChanged;
  final ValueChanged<String> onWordSubmitted;
  final VoidCallback onLetterTick;
  final VoidCallback onShuffle;

  @override
  State<LetterWheel> createState() => _LetterWheelState();
}

class _LetterWheelState extends State<LetterWheel>
    with SingleTickerProviderStateMixin {
  final List<int> _selectedIndices = [];
  Offset? _dragPos;
  late final AnimationController _shuffleAnim;

  static const double _wheelSize = 236;
  static const double _nodeSize = 56;

  @override
  void initState() {
    super.initState();
    _shuffleAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  @override
  void didUpdateWidget(covariant LetterWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shuffleNonce != widget.shuffleNonce) {
      _selectedIndices.clear();
      _dragPos = null;
      _shuffleAnim.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _shuffleAnim.dispose();
    super.dispose();
  }

  List<Offset> _nodeCenters() {
    final center = const Offset(_wheelSize / 2, _wheelSize / 2);
    final radius = (_wheelSize - _nodeSize) / 2 - 10;
    final count = widget.letters.length;
    return List.generate(count, (i) {
      final angle = -pi / 2 + (2 * pi * i) / count;
      return Offset(
        center.dx + cos(angle) * radius,
        center.dy + sin(angle) * radius,
      );
    });
  }

  int? _hitTestNode(Offset localPos, List<Offset> centers) {
    const hitRadius = _nodeSize * 0.56;
    for (var i = 0; i < centers.length; i++) {
      if ((localPos - centers[i]).distance <= hitRadius) {
        return i;
      }
    }
    return null;
  }

  String _currentWord() {
    final buf = StringBuffer();
    for (final idx in _selectedIndices) {
      if (idx < widget.letters.length) {
        buf.write(widget.letters[idx]);
      }
    }
    return buf.toString();
  }

  void _handlePointerStart(Offset localPos) {
    final centers = _nodeCenters();
    final hit = _hitTestNode(localPos, centers);
    if (hit == null) return;
    setState(() {
      _selectedIndices
        ..clear()
        ..add(hit);
      _dragPos = localPos;
    });
    widget.onLetterTick();
    widget.onWordChanged(_currentWord());
  }

  void _handlePointerMove(Offset localPos) {
    if (_selectedIndices.isEmpty) {
      _handlePointerStart(localPos);
      return;
    }
    final centers = _nodeCenters();
    final hit = _hitTestNode(localPos, centers);

    var changed = false;
    if (hit != null) {
      if (_selectedIndices.length >= 2 &&
          _selectedIndices[_selectedIndices.length - 2] == hit) {
        // Dragging back onto the previous node removes the last letter.
        _selectedIndices.removeLast();
        changed = true;
      } else if (!_selectedIndices.contains(hit)) {
        _selectedIndices.add(hit);
        changed = true;
      }
    }

    setState(() {
      _dragPos = localPos;
    });

    if (changed) {
      widget.onLetterTick();
      widget.onWordChanged(_currentWord());
    }
  }

  void _handlePointerEnd() {
    if (_selectedIndices.isEmpty) return;
    final word = _currentWord();
    setState(() {
      _selectedIndices.clear();
      _dragPos = null;
    });
    widget.onWordSubmitted(word);
  }

  @override
  Widget build(BuildContext context) {
    final centers = _nodeCenters();

    return SizedBox(
      width: _wheelSize,
      height: _wheelSize,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (details) => _handlePointerStart(details.localPosition),
        onPanUpdate: (details) => _handlePointerMove(details.localPosition),
        onPanEnd: (_) => _handlePointerEnd(),
        onPanCancel: _handlePointerEnd,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Soft frosted circular wheel plate
            Container(
              width: _wheelSize,
              height: _wheelSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.28),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.55),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.palette.accent.withValues(alpha: 0.16),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
            ),

            // Connecting swipe trail line
            Positioned.fill(
              child: CustomPaint(
                painter: _SwipeTrailPainter(
                  selectedIndices: _selectedIndices,
                  centers: centers,
                  dragPos: _dragPos,
                  lineColor: widget.palette.primary,
                ),
              ),
            ),

            // Center shuffle button
            AnimatedBuilder(
              animation: _shuffleAnim,
              builder: (context, child) {
                return Transform.rotate(
                  angle: _shuffleAnim.value * pi,
                  child: child,
                );
              },
              child: Material(
                color: Colors.white.withValues(alpha: 0.85),
                shape: const CircleBorder(),
                elevation: 0,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: widget.onShuffle,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(
                      Icons.shuffle_rounded,
                      color: widget.palette.accent,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),

            // Letter nodes
            for (var i = 0; i < widget.letters.length; i++)
              Positioned(
                left: centers[i].dx - _nodeSize / 2,
                top: centers[i].dy - _nodeSize / 2,
                width: _nodeSize,
                height: _nodeSize,
                child: _LetterNode(
                  letter: widget.letters[i],
                  selected: _selectedIndices.contains(i),
                  palette: widget.palette,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LetterNode extends StatelessWidget {
  const _LetterNode({
    required this.letter,
    required this.selected,
    required this.palette,
  });

  final String letter;
  final bool selected;
  final WonderPalette palette;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: selected ? 1.14 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 110),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? palette.primary : Colors.white.withValues(alpha: 0.94),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? palette.accent.withValues(alpha: 0.35)
                  : Colors.black.withValues(alpha: 0.14),
              blurRadius: selected ? 10 : 5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          letter,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: selected ? Colors.white : AppTheme.inkDark,
            height: 1.0,
          ),
        ),
      ),
    );
  }
}

class _SwipeTrailPainter extends CustomPainter {
  const _SwipeTrailPainter({
    required this.selectedIndices,
    required this.centers,
    required this.dragPos,
    required this.lineColor,
  });

  final List<int> selectedIndices;
  final List<Offset> centers;
  final Offset? dragPos;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (selectedIndices.isEmpty) return;

    final paint = Paint()
      ..color = lineColor.withValues(alpha: 0.85)
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path()..moveTo(centers[selectedIndices.first].dx, centers[selectedIndices.first].dy);
    for (var i = 1; i < selectedIndices.length; i++) {
      final p = centers[selectedIndices[i]];
      path.lineTo(p.dx, p.dy);
    }
    if (dragPos != null) {
      path.lineTo(dragPos!.dx, dragPos!.dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SwipeTrailPainter oldDelegate) {
    return true;
  }
}
