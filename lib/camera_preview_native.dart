import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import 'live_pose_native.dart';
import 'skeleton_painter.dart';

/// Shows the phone camera preview and draws the tracked body on top of it.
class CameraPreviewView extends StatelessWidget {
  const CameraPreviewView({super.key, required this.controller});

  final LivePoseController controller;

  @override
  Widget build(BuildContext context) {
    final camera = controller.cameraController;
    if (camera == null || !camera.value.isInitialized) {
      return const SizedBox.shrink();
    }
    return Center(
      child: AspectRatio(
        aspectRatio: controller.previewAspect,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CameraPreview(camera),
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
      ),
    );
  }
}
