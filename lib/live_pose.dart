/// Camera + pose feed for the current platform.
///
/// The web build runs Google's MediaPipe Pose Landmarker on the camera stream.
/// Other platforms use a stub until the phone camera path is added.
library;

export 'live_pose_stub.dart' if (dart.library.js_interop) 'live_pose_web.dart';
