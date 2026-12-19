import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import 'live_pose_web.dart';
import 'skeleton_painter.dart';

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
                painter: SkeletonPainter(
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
