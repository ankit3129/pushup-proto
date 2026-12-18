import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import 'live_pose_web.dart';
import 'rep_counter.dart';

/// Shows the camera video and draws the tracked body on top of it.
class CameraPreviewView extends StatelessWidget {
  const CameraPreviewView({super.key, required this.controller});

  final LivePoseController controller;

  @override
  Widget build(BuildContext context) {
    final size = controller.frameSize;
    if (size == null || size.width <= 0 || size.height <= 0) {
      return const SizedBox.shrink();
    }
    return AspectRatio(
      aspectRatio: size.width / size.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          HtmlElementView.fromTagName(
            tagName: 'div',
            onElementCreated: (element) {
              controller.mountVideo(element as web.HTMLElement);
            },
          ),
          IgnorePointer(
            child: ClipRect(
              child: CustomPaint(
                painter: _SkeletonPainter(
                  points: controller.posePoints,
                  mirrored: controller.mirrored,
                  snapshot: controller.snapshot,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SkeletonPainter extends CustomPainter {
  _SkeletonPainter({
    required this.points,
    required this.mirrored,
    required this.snapshot,
  });

  final List<PosePoint>? points;
  final bool mirrored;
  final CounterUpdate snapshot;

  /// Shoulders, elbows and wrists. These are enough for upper-body mode.
  static const Set<int> _upperBodyPoints = {11, 12, 13, 14, 15, 16};

  /// Shoulders, elbows, wrists, hips, knees and ankles.
  static const Set<int> _fullBodyPoints = {
    11,
    12,
    13,
    14,
    15,
    16,
    23,
    24,
    25,
    26,
    27,
    28,
  };

  static const List<(int, int)> _upperBodyConnections = [
    (11, 12),
    (11, 13),
    (13, 15),
    (12, 14),
    (14, 16),
  ];

  static const List<(int, int)> _fullBodyConnections = [
    (11, 12),
    (11, 13),
    (13, 15),
    (12, 14),
    (14, 16),
    (11, 23),
    (12, 24),
    (23, 24),
    (23, 25),
    (25, 27),
    (24, 26),
    (26, 28),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final pts = points;
    if (!snapshot.visible || pts == null || pts.length < 33) return;

    final color = switch (snapshot.tone) {
      CounterTone.good => const Color(0xFF6EE7A0),
      CounterTone.info => const Color(0xFF8DB8FF),
      CounterTone.warn => const Color(0xFFFFC266),
      CounterTone.bad => const Color(0xFFFF7B7B),
      CounterTone.neutral => Colors.white70,
    };

    final keyPoints = snapshot.upperBodyOnly
        ? _upperBodyPoints
        : _fullBodyPoints;
    final connections = snapshot.upperBodyOnly
        ? _upperBodyConnections
        : _fullBodyConnections;

    // The model guesses points outside the frame. Never draw those.
    bool seen(int index) {
      final p = pts[index];
      return p.visibility >= 0.5 &&
          p.x >= 0 &&
          p.x <= 1 &&
          p.y >= 0 &&
          p.y <= 1;
    }

    Offset offsetOf(int index) {
      final p = pts[index];
      final x = mirrored ? 1 - p.x : p.x;
      return Offset(x * size.width, p.y * size.height);
    }

    final line = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final (a, b) in connections) {
      if (!keyPoints.contains(a) || !keyPoints.contains(b)) continue;
      if (!seen(a) || !seen(b)) continue;
      canvas.drawLine(offsetOf(a), offsetOf(b), line);
    }

    final dot = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    for (final index in keyPoints) {
      if (!seen(index)) continue;
      canvas.drawCircle(offsetOf(index), 4.5, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _SkeletonPainter oldDelegate) {
    return oldDelegate.snapshot != snapshot ||
        oldDelegate.points != points ||
        oldDelegate.mirrored != mirrored;
  }
}
