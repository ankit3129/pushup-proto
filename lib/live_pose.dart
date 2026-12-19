/// Camera + pose feed for the current platform.
///
/// The web build runs Google's MediaPipe Pose Landmarker on the camera stream.
/// Phones and other native platforms run the same landmarker on the live
/// camera image stream. Other builds use a stub.
library;

export 'live_pose_stub.dart'
    if (dart.library.js_interop) 'live_pose_web.dart'
    if (dart.library.io) 'live_pose_native.dart';
