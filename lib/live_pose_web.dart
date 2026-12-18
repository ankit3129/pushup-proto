import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';
import 'package:web/web.dart' as web;

import 'rep_counter.dart';

/// One camera the browser can use.
class CameraChoice {
  const CameraChoice({required this.id, required this.label});

  final String id;
  final String label;
}

/// Runs MediaPipe Pose Landmarker on the browser camera stream.
///
/// Frames stay on this device. Each camera frame goes to the landmarker, and
/// the returned body points go to [counter], which decides the reps.
class LivePoseController extends ChangeNotifier {
  final PushupRepCounter counter = PushupRepCounter();

  final web.HTMLVideoElement _video = web.HTMLVideoElement()
    ..autoplay = true
    ..muted = true
    ..playsInline = true;

  final Stopwatch _clock = Stopwatch()..start();

  web.MediaStream? _stream;
  PoseLandmarker? _task;
  StreamSubscription<PoseLandmarkerResult>? _results;
  Timer? _timer;
  bool _submitting = false;
  double _lastVideoTime = -1;
  int _lastTimestamp = -1;
  bool _disposed = false;
  bool _initializing = false;
  bool _stalledHandled = false;
  int _lastFrameAtMs = 0;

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

  int get droppedFrames => _task?.droppedFrames ?? 0;

  /// Loads the pose model. Tries the GPU first, then the CPU. The runtime is
  /// served from this app first, then from the public CDN if it is missing.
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
      for (final baseUrl in const [
        'mediapipe/',
        MediaPipeWebRuntime.defaultBaseUrl,
      ]) {
        MediaPipeWebRuntime.baseUrl = baseUrl;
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
        if (task != null) break;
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

  /// Lists the cameras the browser can use. Labels may be empty until the
  /// browser has camera permission; the picker then shows "Camera 1" and so on.
  Future<void> refreshCameras() async {
    if (_disposed) return;
    try {
      final devices = await web.window.navigator.mediaDevices
          .enumerateDevices()
          .toDart;
      final found = <CameraChoice>[];
      for (final device in devices.toDart) {
        if (device.kind != 'videoinput') continue;
        final id = device.deviceId;
        if (id.isEmpty) continue;
        final rawLabel = device.label.trim();
        found.add(
          CameraChoice(
            id: id,
            label: rawLabel.isEmpty ? 'Camera ${found.length + 1}' : rawLabel,
          ),
        );
      }
      cameras = found;
      final selected = selectedCameraId;
      if (selected != null && !found.any((c) => c.id == selected)) {
        selectedCameraId = found.length == 1 ? found.first.id : null;
      } else if (selected == null && found.length == 1) {
        selectedCameraId = found.first.id;
      }
      if (!_disposed) notifyListeners();
    } catch (_) {
      // Some browsers block device names. Keep the current list.
    }
  }

  /// Chooses the camera used by the next [startCamera] call.
  void selectCamera(String? id) {
    if (cameraRunning || cameraStarting) return;
    selectedCameraId = id;
    if (!_disposed) notifyListeners();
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

  Future<void> startCamera() async {
    if (_disposed || cameraRunning || cameraStarting) return;
    if (_task == null) {
      error = 'The pose model is not ready yet. Wait for it to load, then try again.';
      notifyListeners();
      return;
    }
    cameraStarting = true;
    error = null;
    notifyListeners();
    try {
      final chosenId = selectedCameraId;
      final constraints = <String, Object>{
        'width': {'ideal': 1280},
        'height': {'ideal': 720},
        if (chosenId != null && chosenId.isNotEmpty)
          'deviceId': {'exact': chosenId}
        else
          'facingMode': {'ideal': 'user'},
      };
      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(
            web.MediaStreamConstraints(
              video: constraints.jsify()!,
              audio: false.toJS,
            ),
          )
          .toDart;
      if (_disposed) {
        _stopTracks(stream);
        return;
      }
      _stream = stream;
      _video.srcObject = stream;
      await _video.play().toDart;
      if (_video.videoWidth == 0 || _video.videoHeight == 0) {
        await _video.onLoadedMetadata.first.timeout(
          const Duration(seconds: 10),
        );
      }
      final width = _video.videoWidth.toDouble();
      final height = _video.videoHeight.toDouble();
      if (width <= 0 || height <= 0) {
        throw StateError('The camera did not report a frame size.');
      }
      frameSize = Size(width, height);
      mirrored = true;
      _video.style.transform = 'scaleX(-1)';
      _lastVideoTime = -1;
      _lastFrameAtMs = _clock.elapsedMilliseconds;
      _stalledHandled = false;
      final tracks = stream.getVideoTracks().toDart;
      final label = tracks.isEmpty ? '' : tracks.first.label.trim();
      cameraLabel = label.isEmpty ? null : label;
      framesProcessed = 0;
      framesSubmitted = 0;
      counter.resetProgress();
      posePoints = null;
      snapshot = CounterUpdate.initial;
      cameraRunning = true;
      cameraStarting = false;
      _timer = Timer.periodic(const Duration(milliseconds: 33), (_) => _tick());
      notifyListeners();
      unawaited(refreshCameras());
    } catch (failure) {
      cameraStarting = false;
      cameraRunning = false;
      error = _cameraError(failure);
      await _releaseStream();
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> stopCamera() async {
    _timer?.cancel();
    _timer = null;
    final wasActive = cameraRunning || cameraStarting;
    cameraRunning = false;
    cameraStarting = false;
    _stalledHandled = false;
    await _releaseStream();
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

  /// Puts the video element inside the page element that Flutter creates for
  /// the preview.
  void mountVideo(web.HTMLElement container) {
    container.style
      ..position = 'relative'
      ..width = '100%'
      ..height = '100%'
      ..overflow = 'hidden'
      ..backgroundColor = '#000000';
    _video.style
      ..position = 'absolute'
      ..left = '0'
      ..top = '0'
      ..width = '100%'
      ..height = '100%'
      ..objectFit = 'contain'
      ..pointerEvents = 'none';
    if (_video.parentNode != null) _video.remove();
    container.append(_video);
  }

  void _tick() {
    if (_disposed || !cameraRunning || _submitting) return;
    final now = _clock.elapsedMilliseconds;
    // readyState 2 = HAVE_CURRENT_DATA: the video has a frame to copy.
    final hasFrame = _video.readyState >= 2 && !_video.paused && !_video.ended;
    final current = _video.currentTime;
    if (hasFrame && current != _lastVideoTime) {
      _lastVideoTime = current;
      _lastFrameAtMs = now;
      final timestamp = math.max(_lastTimestamp + 1, now);
      _lastTimestamp = timestamp;
      unawaited(_submitFrame(timestamp));
      return;
    }
    // A disconnected phone camera or a closed camera app can leave the video
    // on its last picture. Do not stay frozen on that picture.
    final tracks = _stream?.getVideoTracks().toDart ?? const [];
    final trackEnded = tracks.any((track) => track.readyState == 'ended');
    if (trackEnded || now - _lastFrameAtMs > 4000) {
      _handleStalledCamera(trackEnded);
    }
  }

  void _handleStalledCamera(bool trackEnded) {
    if (_stalledHandled || _disposed) return;
    _stalledHandled = true;
    final message = trackEnded
        ? 'The camera was disconnected or closed. Reconnect it or pick another camera, then press Start camera.'
        : 'The camera stopped sending new frames. Check the camera or cable, or pick another camera, then press Start camera.';
    unawaited(_stopAfterStall(message));
  }

  Future<void> _stopAfterStall(String message) async {
    await stopCamera();
    error = message;
    if (!_disposed) notifyListeners();
    unawaited(refreshCameras());
  }

  Future<void> _submitFrame(int timestamp) async {
    _submitting = true;
    web.ImageBitmap? bitmap;
    try {
      bitmap = await web.window.createImageBitmap(_video).toDart;
      if (_disposed || !cameraRunning || _task == null) {
        bitmap.close();
        return;
      }
      final image = VisionImage.fromBrowserFrame(
        bitmap,
        width: bitmap.width,
        height: bitmap.height,
      );
      framesSubmitted++;
      // The task owns the bitmap now. It closes it after inference, or when a
      // newer frame replaces it.
      _task!.detectAsync(image, timestampMilliseconds: timestamp);
      bitmap = null;
    } catch (failure) {
      debugPrint('Could not send a camera frame to the pose model: $failure');
    } finally {
      bitmap?.close();
      _submitting = false;
    }
  }

  void _onResult(PoseLandmarkerResult result) {
    if (_disposed || !cameraRunning) return;
    final timestamp =
        result.timestampMilliseconds ?? _clock.elapsedMilliseconds;
    final imageWidth = result.imageWidth;
    final imageHeight = result.imageHeight;
    final aspect = imageWidth > 0 && imageHeight > 0
        ? imageWidth / imageHeight
        : 16 / 9;
    if (frameSize == null && imageWidth > 0 && imageHeight > 0) {
      frameSize = Size(imageWidth.toDouble(), imageHeight.toDouble());
    }

    List<PosePoint>? points;
    if (result.poseLandmarks.isNotEmpty) {
      final first = result.poseLandmarks.first;
      if (first.length >= 33) {
        points = [
          for (final p in first)
            PosePoint(x: p.x, y: p.y, visibility: p.visibility ?? 1.0),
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
    error = 'Pose detection stopped: ${_shortError(failure)}';
    unawaited(stopCamera());
    if (!_disposed) notifyListeners();
  }

  Future<void> _releaseStream() async {
    final stream = _stream;
    _stream = null;
    if (stream != null) _stopTracks(stream);
    _video.srcObject = null;
  }

  void _stopTracks(web.MediaStream stream) {
    for (final track in stream.getVideoTracks().toDart) {
      track.stop();
    }
  }

  String _cameraError(Object failure) {
    final text = failure.toString();
    final lower = text.toLowerCase();
    if (lower.contains('notallowed') ||
        lower.contains('permission') ||
        lower.contains('denied')) {
      return 'Camera permission is blocked. Allow camera access for this page in the browser, then press Start camera again.';
    }
    if (lower.contains('notfound') || lower.contains('devicesnotfound')) {
      return 'No camera was found. Connect a camera, then try again.';
    }
    if (lower.contains('notreadable') ||
        lower.contains('could not start video source')) {
      return 'The camera is busy in another app. Close that app, then try again.';
    }
    if (lower.contains('security') || lower.contains('secure')) {
      return 'The browser allows the camera only on localhost or HTTPS. Open the app from localhost or HTTPS.';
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
    _timer?.cancel();
    _timer = null;
    final stream = _stream;
    _stream = null;
    if (stream != null) _stopTracks(stream);
    _video.srcObject = null;
    _results?.cancel();
    _results = null;
    final task = _task;
    _task = null;
    if (task != null) unawaited(task.dispose());
    _video.remove();
    super.dispose();
  }
}
