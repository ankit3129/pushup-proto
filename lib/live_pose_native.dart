import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:mediapipe_vision/mediapipe_vision.dart';

import 'rep_counter.dart';

/// One camera the phone can use.
class CameraChoice {
  const CameraChoice({required this.id, required this.label});

  final String id;
  final String label;
}

/// Runs MediaPipe Pose Landmarker on the phone's live camera stream.
///
/// Frames stay on this device. Each camera frame is turned upright and sent to
/// the landmarker, and the returned body points go to [counter], which decides
/// the reps. The maths is the same as the web build.
class LivePoseController extends ChangeNotifier {
  final PushupRepCounter counter = PushupRepCounter();

  final Stopwatch _clock = Stopwatch()..start();

  PoseLandmarker? _task;
  StreamSubscription<PoseLandmarkerResult>? _results;
  CameraController? _camera;
  List<CameraDescription> _descriptions = const [];

  /// Frame size and turn for each frame sent to the model, keyed by timestamp.
  final Map<int, ({int width, int height, int rotation})> _frames = {};

  bool _disposed = false;
  bool _initializing = false;
  int _lastTimestamp = -1;

  CounterUpdate snapshot = CounterUpdate.initial;
  List<PosePoint>? posePoints;
  Size? frameSize;
  bool mirrored = false;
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

  int get droppedFrames => _task?.droppedFrames ?? 0;

  /// The open camera, for the preview widget. Null when the camera is off.
  CameraController? get cameraController => _camera;

  /// Width over height of the upright preview box.
  double get previewAspect {
    final size = frameSize;
    if (size != null && size.width > 0 && size.height > 0) {
      return size.width / size.height;
    }
    final camera = _camera;
    if (camera != null && camera.value.isInitialized) {
      final value = camera.value;
      final portrait =
          value.deviceOrientation == DeviceOrientation.portraitUp ||
          value.deviceOrientation == DeviceOrientation.portraitDown;
      final ratio = value.aspectRatio;
      if (ratio > 0) return portrait ? 1 / ratio : ratio;
    }
    return 4 / 3;
  }

  /// Loads the pose model. Tries the GPU first, then the CPU.
  Future<void> init() async {
    if (_initializing || _task != null || _disposed) return;
    _initializing = true;
    modelLoading = true;
    error = null;
    notifyListeners();

    Object? lastFailure;
    try {
      PoseLandmarker? task;
      var gpu = false;
      for (final delegate in const [Delegate.gpu, Delegate.cpu]) {
        try {
          task = await PoseLandmarker.create(_options(delegate));
          gpu = delegate == Delegate.gpu;
          break;
        } catch (failure) {
          lastFailure = failure;
          task = null;
        }
      }
      if (task == null) {
        throw StateError(
          lastFailure == null
              ? 'The pose model did not start.'
              : _shortError(lastFailure),
        );
      }
      if (_disposed) {
        await task.dispose();
        return;
      }
      _task = task;
      usingGpu = gpu;
      modelReady = true;
      // Listen before the first frame, as Google requires a result listener.
      _results = task.results.listen(_onResult, onError: _onTaskError);
    } catch (failure) {
      error = 'Could not load the pose model: ${_shortError(failure)}';
      modelReady = false;
    } finally {
      modelLoading = false;
      _initializing = false;
      unawaited(refreshCameras());
      if (!_disposed) notifyListeners();
    }
  }

  PoseLandmarkerOptions _options(Delegate delegate) => PoseLandmarkerOptions(
    model: VisionModels.poseLandmarker,
    runningMode: RunningMode.liveStream,
    delegate: delegate,
    numPoses: 1,
    minPoseDetectionConfidence: 0.5,
    minPosePresenceConfidence: 0.5,
    minTrackingConfidence: 0.5,
  );

  /// Lists the phone's cameras.
  Future<void> refreshCameras() async {
    if (_disposed) return;
    try {
      final found = await availableCameras();
      if (_disposed) return;
      _descriptions = found;
      final labels = _labels(found);
      cameras = [
        for (var i = 0; i < found.length; i++)
          CameraChoice(id: '$i', label: labels[i]),
      ];
      final selected = selectedCameraId;
      if (selected != null && !cameras.any((c) => c.id == selected)) {
        selectedCameraId = null;
      }
      if (selectedCameraId == null && found.isNotEmpty) {
        selectedCameraId = '${_defaultIndex(found)}';
      }
      notifyListeners();
    } catch (_) {
      // Keep the current list. The camera can still start without it.
    }
  }

  /// Chooses the camera used by the next [startCamera] call.
  void selectCamera(String? id) {
    if (cameraRunning || cameraStarting) return;
    selectedCameraId = id;
    if (!_disposed) notifyListeners();
  }

  Future<void> startCamera() async {
    if (_disposed || cameraRunning || cameraStarting) return;
    final task = _task;
    if (task == null) {
      error =
          'The pose model is not ready yet. Wait for it to load, then try again.';
      notifyListeners();
      return;
    }
    cameraStarting = true;
    error = null;
    notifyListeners();
    try {
      var descriptions = _descriptions;
      if (descriptions.isEmpty) {
        descriptions = await availableCameras();
        _descriptions = descriptions;
        final labels = _labels(descriptions);
        cameras = [
          for (var i = 0; i < descriptions.length; i++)
            CameraChoice(id: '$i', label: labels[i]),
        ];
      }
      if (descriptions.isEmpty) {
        throw StateError('No camera was found on this device.');
      }
      final index = _chosenIndex(descriptions);
      final description = descriptions[index];
      final previous = _camera;
      _camera = null;
      if (previous != null) await _disposeCamera(previous);
      if (_disposed) {
        cameraStarting = false;
        return;
      }
      final camera = CameraController(
        description,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await camera.initialize();
      if (_disposed) {
        await _disposeCamera(camera);
        return;
      }
      _camera = camera;
      _frames.clear();
      posePoints = null;
      frameSize = null;
      mirrored = description.lensDirection == CameraLensDirection.front;
      cameraLabel = _labels(descriptions)[index];
      framesProcessed = 0;
      framesSubmitted = 0;
      counter.resetProgress();
      snapshot = CounterUpdate.initial;
      cameraRunning = true;
      await camera.startImageStream(_onFrame);
      if (_disposed || !cameraRunning) return;
      cameraStarting = false;
      notifyListeners();
    } catch (failure) {
      cameraStarting = false;
      cameraRunning = false;
      error = _cameraError(failure);
      final camera = _camera;
      _camera = null;
      if (camera != null) await _disposeCamera(camera);
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> stopCamera() async {
    final wasActive = cameraRunning || cameraStarting;
    cameraRunning = false;
    cameraStarting = false;
    final camera = _camera;
    _camera = null;
    if (camera != null) await _disposeCamera(camera);
    _frames.clear();
    posePoints = null;
    frameSize = null;
    cameraLabel = null;
    counter.resetProgress();
    snapshot = CounterUpdate.initial;
    if (wasActive && !_disposed) notifyListeners();
  }

  void resetCount() {
    counter.reset();
    snapshot = cameraRunning ? counter.snapshot : CounterUpdate.initial;
    if (!_disposed) notifyListeners();
  }

  void setMode(PushupMode mode) {
    if (counter.mode == mode) return;
    counter.setMode(mode);
    snapshot = cameraRunning ? counter.snapshot : CounterUpdate.initial;
    if (!_disposed) notifyListeners();
  }

  void _onFrame(CameraImage image) {
    final task = _task;
    final camera = _camera;
    if (_disposed || !cameraRunning || task == null || camera == null) return;
    final timestamp = math.max(_clock.elapsedMilliseconds, _lastTimestamp + 1);
    _lastTimestamp = timestamp;
    final description = camera.description;
    final rotation = _uprightRotation(
      width: image.width,
      height: image.height,
      sensorOrientation: description.sensorOrientation,
      isFront: description.lensDirection == CameraLensDirection.front,
      orientation: camera.value.deviceOrientation,
    );
    _frames[timestamp] = (
      width: image.width,
      height: image.height,
      rotation: rotation,
    );
    // Drop stale frame records if a result never comes back.
    while (_frames.length > 90) {
      _frames.remove(_frames.keys.first);
    }
    try {
      framesSubmitted++;
      // The YUV to RGBA copy is slow on a phone, so it runs only if the task
      // starts the frame. Dropped frames pay nothing.
      task.detectAsync(
        VisionImage.deferred(() => _visionImage(image)),
        timestampMilliseconds: timestamp,
        rotationDegrees: rotation,
      );
    } catch (failure) {
      _fail('Pose detection stopped: ${_shortError(failure)}');
    }
  }

  void _onResult(PoseLandmarkerResult result) {
    if (_disposed || !cameraRunning) return;
    final timestamp = result.timestampMilliseconds ?? _lastTimestamp;
    final info = _frames.remove(timestamp);
    _frames.removeWhere((key, _) => key < timestamp);
    final width = info?.width ?? result.imageWidth;
    final height = info?.height ?? result.imageHeight;
    final rotation = info?.rotation ?? 0;
    final turned = rotation == 90 || rotation == 270;
    final uprightWidth = turned ? height : width;
    final uprightHeight = turned ? width : height;
    final aspect = uprightWidth > 0 && uprightHeight > 0
        ? uprightWidth / uprightHeight
        : 16 / 9;
    if (uprightWidth > 0 && uprightHeight > 0) {
      frameSize = Size(uprightWidth.toDouble(), uprightHeight.toDouble());
    }

    // The model takes the turn into account but reports landmarks in the frame
    // as delivered. Turn them the same way so the counter sees an upright
    // body, the same as the web build.
    (double, double) turn(double x, double y) => switch (rotation) {
      90 => (1 - y, x),
      180 => (1 - x, 1 - y),
      270 => (y, 1 - x),
      _ => (x, y),
    };

    List<PosePoint>? points;
    if (result.poseLandmarks.isNotEmpty) {
      final first = result.poseLandmarks.first;
      if (first.length >= 33) {
        points = [
          for (final p in first)
            () {
              final (x, y) = turn(p.x, p.y);
              return PosePoint(x: x, y: y, visibility: p.visibility ?? 1.0);
            }(),
        ];
      }
    }
    List<PosePoint3D>? worldPoints;
    if (result.poseWorldLandmarks.isNotEmpty) {
      final world = result.poseWorldLandmarks.first;
      if (world.length >= 33) {
        worldPoints = [
          for (final p in world) PosePoint3D(x: p.x, y: p.y, z: p.z),
        ];
      }
    }
    posePoints = points;
    snapshot = counter.update(
      points,
      timestampMs: timestamp.toDouble(),
      aspectRatio: aspect,
      worldLandmarks: worldPoints,
    );
    framesProcessed++;
    if (!_disposed) notifyListeners();
  }

  void _onTaskError(Object failure) {
    if (_disposed) return;
    _fail('Pose detection stopped: ${_shortError(failure)}');
  }

  void _fail(String message) {
    if (_disposed) return;
    error = message;
    unawaited(_stopAfterFailure());
  }

  Future<void> _stopAfterFailure() async {
    await stopCamera();
    if (!_disposed) notifyListeners();
  }

  Future<void> _disposeCamera(CameraController camera) async {
    try {
      if (camera.value.isStreamingImages) {
        await camera.stopImageStream();
      }
    } catch (_) {
      // The stream may already be closed.
    }
    try {
      await camera.dispose();
    } catch (_) {
      // The camera may already be released.
    }
  }

  int _chosenIndex(List<CameraDescription> descriptions) {
    final selected = selectedCameraId;
    if (selected != null) {
      final index = int.tryParse(selected);
      if (index != null && index >= 0 && index < descriptions.length) {
        return index;
      }
    }
    return _defaultIndex(descriptions);
  }

  int _defaultIndex(List<CameraDescription> descriptions) {
    final back = descriptions.indexWhere(
      (camera) => camera.lensDirection == CameraLensDirection.back,
    );
    return back < 0 ? 0 : back;
  }

  List<String> _labels(List<CameraDescription> descriptions) {
    final counts = <String, int>{};
    final names = <String>[];
    for (final camera in descriptions) {
      final base = switch (camera.lensDirection) {
        CameraLensDirection.back => 'Back camera',
        CameraLensDirection.front => 'Front camera',
        CameraLensDirection.external => 'External camera',
      };
      final count = (counts[base] ?? 0) + 1;
      counts[base] = count;
      names.add(count == 1 ? base : '$base $count');
    }
    return names;
  }

  /// Clockwise rotation that stands the delivered camera frame upright, from
  /// the known working rules for Android and iOS.
  int _uprightRotation({
    required int width,
    required int height,
    required int sensorOrientation,
    required bool isFront,
    required DeviceOrientation orientation,
  }) {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final portrait =
          orientation == DeviceOrientation.portraitUp ||
          orientation == DeviceOrientation.portraitDown;
      if (!portrait || height >= width) return 0;
      return sensorOrientation == 90 || sensorOrientation == 270
          ? sensorOrientation
          : 0;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      final deviceRotation = switch (orientation) {
        DeviceOrientation.portraitUp => 0,
        DeviceOrientation.landscapeLeft => 90,
        DeviceOrientation.portraitDown => 180,
        DeviceOrientation.landscapeRight => 270,
      };
      final total = isFront
          ? (sensorOrientation + deviceRotation) % 360
          : (sensorOrientation - deviceRotation + 360) % 360;
      return total == 90 || total == 180 || total == 270 ? total : 0;
    }
    return 0;
  }

  String _cameraError(Object failure) {
    final text = failure is CameraException
        ? '${failure.code} ${failure.description ?? ''}'
        : failure.toString();
    final lower = text.toLowerCase();
    if (lower.contains('permission') ||
        lower.contains('accessdenied') ||
        lower.contains('denied')) {
      return 'Camera permission is blocked. Allow camera access for this app in the phone settings, then press Start camera again.';
    }
    if (lower.contains('notfound') ||
        lower.contains('no camera') ||
        lower.contains('nocamera')) {
      return 'No camera was found on this device.';
    }
    return 'Could not start the camera. ${_shortError(failure)}';
  }

  String _shortError(Object failure) {
    var text = failure.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    text = text.replaceAll('\n', ' ').trim();
    if (text.length > 220) text = '${text.substring(0, 220)}…';
    return text;
  }

  @override
  void dispose() {
    _disposed = true;
    cameraRunning = false;
    cameraStarting = false;
    final camera = _camera;
    _camera = null;
    if (camera != null) unawaited(_disposeCamera(camera));
    _frames.clear();
    _results?.cancel();
    _results = null;
    final task = _task;
    _task = null;
    if (task != null) unawaited(task.dispose());
    super.dispose();
  }
}

/// Builds the pixel image for MediaPipe from one camera frame, without turning
/// or resizing it.
VisionImage _visionImage(CameraImage image) {
  final planes = image.planes;
  if (image.format.group == ImageFormatGroup.bgra8888 && planes.length == 1) {
    return VisionImage.fromPixels(
      pixels: planes.single.bytes,
      width: image.width,
      height: image.height,
      bytesPerRow: planes.single.bytesPerRow,
      format: image.format.raw == 'RGBA'
          ? VisionPixelFormat.rgba
          : VisionPixelFormat.bgra,
    );
  }
  if (image.format.group == ImageFormatGroup.yuv420 && planes.length == 3) {
    return VisionImage.fromPixels(
      pixels: _yuv420ToRgba(
        width: image.width,
        height: image.height,
        y: planes[0].bytes,
        u: planes[1].bytes,
        v: planes[2].bytes,
        yRowStride: planes[0].bytesPerRow,
        uvRowStride: planes[1].bytesPerRow,
        vRowStride: planes[2].bytesPerRow,
        yPixelStride: planes[0].bytesPerPixel ?? 1,
        uvPixelStride: planes[1].bytesPerPixel ?? 1,
        vPixelStride: planes[2].bytesPerPixel ?? 1,
      ),
      width: image.width,
      height: image.height,
      format: VisionPixelFormat.rgba,
    );
  }
  throw StateError('Unsupported camera format: ${image.format.group}');
}

/// Android YUV_420_888 planes may be planar or interleaved and row-padded.
Uint8List _yuv420ToRgba({
  required int width,
  required int height,
  required Uint8List y,
  required Uint8List u,
  required Uint8List v,
  required int yRowStride,
  required int uvRowStride,
  required int vRowStride,
  int yPixelStride = 1,
  int uvPixelStride = 1,
  int vPixelStride = 1,
}) {
  void validate(Uint8List plane, int cols, int rows, int row, int pixel) {
    if (cols <= 0 ||
        rows <= 0 ||
        pixel <= 0 ||
        row < (cols - 1) * pixel + 1 ||
        plane.length < (rows - 1) * row + (cols - 1) * pixel + 1) {
      throw ArgumentError('Invalid YUV plane dimensions or strides');
    }
  }

  validate(y, width, height, yRowStride, yPixelStride);
  validate(u, (width + 1) ~/ 2, (height + 1) ~/ 2, uvRowStride, uvPixelStride);
  validate(v, (width + 1) ~/ 2, (height + 1) ~/ 2, vRowStride, vPixelStride);
  final rgba = Uint8List(width * height * 4);
  int byte(int numerator) => (numerator / 256).floor().clamp(0, 255);
  for (var row = 0; row < height; row++) {
    for (var col = 0; col < width; col++) {
      final luma = y[row * yRowStride + col * yPixelStride] - 16;
      final cb =
          u[(row ~/ 2) * uvRowStride + (col ~/ 2) * uvPixelStride] - 128;
      final cr =
          v[(row ~/ 2) * vRowStride + (col ~/ 2) * vPixelStride] - 128;
      final i = (row * width + col) * 4;
      rgba[i] = byte(298 * luma + 409 * cr + 128);
      rgba[i + 1] = byte(298 * luma - 100 * cb - 208 * cr + 128);
      rgba[i + 2] = byte(298 * luma + 516 * cb + 128);
      rgba[i + 3] = 255;
    }
  }
  return rgba;
}
