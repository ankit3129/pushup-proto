import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';

import 'rep_counter.dart';

/// One camera the browser can use.
class CameraChoice {
  const CameraChoice({required this.id, required this.label});

  final String id;
  final String label;
}

/// Off-web placeholder. The camera pose feed for this prototype runs in the
/// browser build. Phone camera support is added after the prototype.
class LivePoseController extends ChangeNotifier {
  final PushupRepCounter counter = PushupRepCounter();

  CounterUpdate snapshot = CounterUpdate.initial;
  List<PosePoint>? posePoints;
  Size? frameSize;
  bool mirrored = true;
  bool modelLoading = false;
  bool modelReady = false;
  bool cameraStarting = false;
  bool cameraRunning = false;
  bool usingGpu = false;
  String? error;
  List<CameraChoice> cameras = const [];
  String? selectedCameraId;
  String? cameraLabel;
  int framesProcessed = 0;
  int framesSubmitted = 0;

  int get droppedFrames => 0;

  Future<void> init() async {
    error =
        'The camera counter in this prototype runs in the web build. '
        'Start it with flutter run -d chrome, or build the web release.';
    notifyListeners();
  }

  Future<void> refreshCameras() async {}

  void selectCamera(String? id) {
    selectedCameraId = id;
  }

  Future<void> startCamera() async {}

  Future<void> stopCamera() async {}

  void resetCount() {
    counter.reset();
    snapshot = CounterUpdate.initial;
    notifyListeners();
  }

  void setMode(PushupMode mode) {
    if (counter.mode == mode) return;
    counter.setMode(mode);
    snapshot = CounterUpdate.initial;
    notifyListeners();
  }
}
