import 'package:flutter/material.dart';
import '../models/episode.dart';

/// Dibuja el camino usando LAS MISMAS posiciones que usa la pantalla.
/// Así se evitan desalineaciones.
class ProgressPath extends StatelessWidget {
  final List<Episode> episodes;
  final Size screenSize;
  final List<Offset> positions; // <— ahora vienen de afuera

  const ProgressPath({
    super.key,
    required this.episodes,
    required this.screenSize,
    required this.positions,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outline.withOpacity(0.85);
    return CustomPaint(
      painter: _PathPainter(
        episodes: episodes,
        positions: positions,
        baseColor: color,
      ),
      size: Size.infinite,
    );
  }
}

class _PathPainter extends CustomPainter {
  final List<Episode> episodes;
  final List<Offset> positions;
  final Color baseColor;

  _PathPainter({
    required this.episodes,
    required this.positions,
    required this.baseColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (positions.length < 2) return;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    const cols = 2;

    for (var i = 0; i < positions.length - 1; i++) {
      final p = positions[i];
      final q = positions[i + 1];

      // Color por estado del siguiente episodio
      final next = episodes[i + 1].status;
      paint.color = switch (next) {
        EpisodeStatus.locked     => baseColor.withOpacity(0.35),
        EpisodeStatus.current    => baseColor,
        EpisodeStatus.completed  => Colors.green.shade400,
      };

      // Misma fila vs salto de fila
      final rowP = i ~/ cols;
      final rowQ = (i + 1) ~/ cols;
      final sameRow = rowP == rowQ;

      final path = Path()..moveTo(p.dx, p.dy);

      if (sameRow) {
        // Curva horizontal suave
        final midX = (p.dx + q.dx) / 2;
        path.cubicTo(midX, p.dy, midX, q.dy, q.dx, q.dy);
      } else {
        // Salto de fila (de derecha a izquierda):
        // Curva vertical suave con control en mitad Y
        final midY = (p.dy + q.dy) / 2;
        path.cubicTo(p.dx, midY, q.dx, midY, q.dx, q.dy);
      }

      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PathPainter oldDelegate) {
    return oldDelegate.positions != positions ||
        oldDelegate.baseColor != baseColor ||
        oldDelegate.episodes != episodes;
  }
}
