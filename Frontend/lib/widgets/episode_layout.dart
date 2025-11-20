import 'dart:ui';

class EpisodeLayout {

  static List<Offset> positionsFor(Size screenSize, int count) {
    final width = screenSize.width;
    final height = screenSize.height;

    const cols = 2;
    final rows = ((count + cols - 1) / cols).floor().clamp(1, 20);

    const horizontalPadding = 0.15; // 15%
    const verticalPadding = 0.10;   // 10%

    final availableWidth  = width  * (1 - 2 * horizontalPadding);
    final availableHeight = height * (1 - 2 * verticalPadding);

    final cellW = availableWidth / cols;
    final cellH = availableHeight / rows;

    final result = <Offset>[];
    for (var i = 0; i < count; i++) {
      final col = i % cols;
      final row = i ~/ cols;

      final x = width  * horizontalPadding + (col + 0.5) * cellW;
      final y = height * verticalPadding    + (row + 0.5) * cellH;

      result.add(Offset(x, y));
    }
    return result;
  }
}
