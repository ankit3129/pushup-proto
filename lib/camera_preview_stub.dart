import 'package:material_ui/material_ui.dart';

import 'live_pose.dart';

class CameraPreviewView extends StatelessWidget {
  const CameraPreviewView({super.key, required this.controller});

  final LivePoseController controller;

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
