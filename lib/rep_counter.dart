import 'dart:math' as math;

/// One body point from the pose model, in image space.
///
/// [x] and [y] are fractions of the frame width and height. [visibility] is
/// how sure the model is that the point is really seen, from 0 to 1.
class PosePoint {
  const PosePoint({required this.x, required this.y, this.visibility = 0});

  final double x;
  final double y;
  final double visibility;
}

/// One 3D body point from the pose model's world landmarks, in meters.
///
/// The axes follow the model: [x] and [y] are right and down, [z] is depth.
/// 3D angles do not depend on the camera angle.
class PosePoint3D {
  const PosePoint3D({required this.x, required this.y, required this.z});

  final double x;
  final double y;
  final double z;
}

/// Which push-up difference the person is doing.
enum PushupMode {
  /// Full push-up. The knees stay off the floor.
  normal,

  /// Knee push-up. The knees stay on the floor and the body-line check is off.
  knees,
}

/// Where the person is in the push-up movement.
enum CounterPhase {
  /// No plank yet. The counter needs straight arms at the top first.
  waiting,

  /// Arms are straight. The person is at the top of the push-up.
  up,

  /// Elbows are bent past the depth line. The person is at the bottom.
  down,
}

/// How the message should read to the person.
enum CounterTone { neutral, info, good, warn, bad }

/// The rules of the push-up counter. Change these to tune it for real people.
class RepCounterConfig {
  const RepCounterConfig({
    this.upAngle = 150,
    this.downAngle = 100,
    this.straightAngle = 150,
    this.minVisibility = 0.3,
    this.armFrames = 3,
    this.minRepMs = 250,
    this.dropoutCancelMs = 4000,
    this.edgeMargin = 0.0,
    this.minCutoff = 1.2,
    this.beta = 0.02,
    this.dCutoff = 1.0,
    this.topArmRatio = 0.92,
    this.bottomArmRatio = 0.80,
    this.maxElbowFlare = 80,
    this.flareBendAngle = 125,
    this.flareBendReach = 0.86,
    this.flareFrames = 4,
    this.minKneeVisibility = 0.15,
    this.kneeFrames = 3,
    this.kneeOnFloorRatio = 0.07,
    this.kneeStraightAngle = 160,
    this.kneeLiftedRatio = 0.55,
  });

  /// Elbow angle at the top. Arms must straighten past this angle.
  final double upAngle;

  /// Elbow angle at the bottom. Elbows must bend past this angle.
  final double downAngle;

  /// Shoulder-hip-ankle angle that counts as a straight body.
  final double straightAngle;

  /// Key points below this confidence count as not seen. Kept low because on
  /// a floor camera the shoulders and arms often drop in confidence while the
  /// chest is low.
  final double minVisibility;

  /// Frames the plank must hold before the counter is ready.
  final int armFrames;

  /// A rep that finishes faster than this from bottom to top is rejected.
  final double minRepMs;

  /// Time out of view that cancels the rep in progress. Long enough to wait
  /// for the person at the bottom of a slow rep while the arms or knees drop
  /// out of view.
  final double dropoutCancelMs;

  /// Points must be inside [edgeMargin, 1 - edgeMargin] on both axes.
  final double edgeMargin;

  /// One Euro filter: lower values smooth more.
  final double minCutoff;

  /// One Euro filter: higher values follow fast movement more closely.
  final double beta;

  /// One Euro filter: smoothing of the speed estimate.
  final double dCutoff;

  /// Upper-body mode: shoulder-to-hand reach at or above this share of the
  /// top reach counts as arms straight.
  final double topArmRatio;

  /// Upper-body mode: shoulder-to-hand reach at or below this share of the
  /// top reach counts as the bottom of the push-up.
  final double bottomArmRatio;

  /// Highest angle allowed between the upper arm and the torso while the
  /// elbows are bent, in degrees. Tucked elbows sit near 45 degrees. Flared
  /// elbows swing out to the side and reach 90 degrees.
  final double maxElbowFlare;

  /// Elbow angle at or below which the elbows count as bent and the flare
  /// check runs.
  final double flareBendAngle;

  /// Upper-body mode: shoulder-to-hand reach at or below this share of the
  /// top reach also counts as bent enough for the flare check.
  final double flareBendReach;

  /// Frames the elbows must stay past [maxElbowFlare] before the rep is marked
  /// bad. One noisy frame does not spoil the rep.
  final int flareFrames;

  /// Key points for the knees need less confidence than the arms. On the floor
  /// the knees are often partly hidden, and it is better to read them than to
  /// skip the knee check.
  final double minKneeVisibility;

  /// Frames the knees must stay wrong before the rep is blocked. One noisy
  /// frame does not spoil a good rep.
  final int kneeFrames;

  /// Knee height above the hands, as a share of the shoulder-to-hand reach.
  /// Knee push-ups sit near 0 and a normal plank near 1. At or below this
  /// share the knees count as on the floor. Kept small because camera angle
  /// and pose noise can push a lifted knee close to the hands.
  final double kneeOnFloorRatio;

  /// 3D angle at the hip between the shoulder and the knee, in degrees. A
  /// straight plank sits near 180. In a knee push-up the knee drops below the
  /// body line, so the angle bends well below this. The height ratio alone is
  /// not enough, because the knee joint sits higher than the wrist joint even
  /// when both touch the floor. Normal mode rejects a bent knee line.
  final double kneeStraightAngle;

  /// In knee mode, at or above this share the knees count as lifted off the
  /// floor, as in a normal push-up.
  final double kneeLiftedRatio;
}

/// The counter's view of the latest frame.
class CounterUpdate {
  const CounterUpdate({
    required this.reps,
    required this.phase,
    required this.visible,
    required this.elbowAngle,
    required this.bodyAngle,
    required this.message,
    required this.tone,
    required this.formOk,
    required this.justCounted,
    required this.lostMs,
    required this.upperBodyOnly,
    this.elbowFlare,
    this.kneeLift,
  });

  static const initial = CounterUpdate(
    reps: 0,
    phase: CounterPhase.waiting,
    visible: false,
    elbowAngle: null,
    bodyAngle: null,
    message: 'Start the camera when you are ready.',
    tone: CounterTone.neutral,
    formOk: true,
    justCounted: false,
    lostMs: 0,
    upperBodyOnly: false,
  );

  final int reps;
  final CounterPhase phase;

  /// True when the shoulders, arms and hands are seen with enough confidence.
  final bool visible;

  /// Smoothed elbow angle in degrees, or null when the body is not visible.
  final double? elbowAngle;

  /// Angle between the upper arm and the torso in degrees, or null when the
  /// 3D body points are missing or the elbows are not bent.
  final double? elbowFlare;

  /// How high the knee sits above the hand, as a share of the shoulder-to-hand
  /// reach. Near 0 means the knees are on the floor. Null when the model does
  /// not see a knee.
  final double? kneeLift;

  /// Smoothed shoulder-hip-ankle angle in degrees, or null when the legs are
  /// not in view.
  final double? bodyAngle;

  final String message;
  final CounterTone tone;

  /// True when the rep in progress still has good form.
  final bool formOk;

  /// True for a short moment after a rep counts.
  final bool justCounted;

  /// How long the body has been out of view, in milliseconds.
  final double lostMs;

  /// True when the legs are not in view, so the counter uses the upper-body
  /// rules: elbow angle and shoulder-to-hand reach.
  final bool upperBodyOnly;
}

/// Smooths a noisy signal. It filters more when the signal is slow and less
/// when it moves fast, so counts do not lag behind real reps.
class OneEuroFilter {
  OneEuroFilter({
    required this.minCutoff,
    required this.beta,
    required this.dCutoff,
  });

  final double minCutoff;
  final double beta;
  final double dCutoff;
  double? _value;
  double _speed = 0;

  void reset() {
    _value = null;
    _speed = 0;
  }

  double filter(double input, double dtSeconds) {
    if (!input.isFinite) return _value ?? 0;
    if (_value == null) {
      _value = input;
      return input;
    }
    final dt = dtSeconds.clamp(0.001, 0.25);
    final speed = (input - _value!) / dt;
    final speedAlpha = _alpha(dCutoff, dt);
    _speed = speedAlpha * speed + (1 - speedAlpha) * _speed;
    final cutoff = minCutoff + beta * _speed.abs();
    final alpha = _alpha(cutoff, dt);
    _value = alpha * input + (1 - alpha) * _value!;
    return _value!;
  }

  double _alpha(double cutoff, double dt) {
    final tau = 1 / (2 * math.pi * cutoff);
    return 1 / (1 + tau / dt);
  }
}

/// Angle at point [b] in 3D, between lines b-a and b-c, in degrees. Null when
/// the two lines overlap. World points are better than image points for joints
/// because the camera angle does not change the result.
double? angleDegrees3D(PosePoint3D a, PosePoint3D b, PosePoint3D c) {
  final ax = a.x - b.x;
  final ay = a.y - b.y;
  final az = a.z - b.z;
  final cx = c.x - b.x;
  final cy = c.y - b.y;
  final cz = c.z - b.z;
  final dot = ax * cx + ay * cy + az * cz;
  final magnitude = math.sqrt(
    (ax * ax + ay * ay + az * az) * (cx * cx + cy * cy + cz * cz),
  );
  if (!(magnitude > 1e-9)) return null;
  final cosine = (dot / magnitude).clamp(-1.0, 1.0);
  return math.acos(cosine) * 180 / math.pi;
}

/// Angle at point [b], between lines b-a and b-c, in degrees.
double angleDegrees(PosePoint a, PosePoint b, PosePoint c) {
  final ax = a.x - b.x;
  final ay = a.y - b.y;
  final cx = c.x - b.x;
  final cy = c.y - b.y;
  final dot = ax * cx + ay * cy;
  final magnitude = math.sqrt((ax * ax + ay * ay) * (cx * cx + cy * cy));
  if (!(magnitude > 1e-9)) return 0;
  final cosine = (dot / magnitude).clamp(-1.0, 1.0);
  return math.acos(cosine) * 180 / math.pi;
}

class _SideReading {
  const _SideReading({
    required this.name,
    required this.minConfidence,
    required this.elbowAngle,
    required this.bodyAngle,
    required this.hasBody,
    required this.armSpan,
    required this.elbowSeen,
  });

  final String name;
  final double minConfidence;
  final double elbowAngle;
  final double? bodyAngle;
  final bool hasBody;
  final double armSpan;
  final bool elbowSeen;
}

/// Counts push-ups from pose landmarks. Give it one frame at a time with
/// [update]. The logic is pure Dart, so tests replay landmark data without a
/// camera.
///
/// When the legs are in view, the counter checks the elbow angle and the
/// shoulder-hip-ankle line. When the legs are out of view, it switches to
/// upper-body mode: the elbow angle and the shoulder-to-hand reach decide the
/// rep. The elbow angle comes from the 3D body points when they exist, because
/// the image angle changes with the camera view.
class PushupRepCounter {
  PushupRepCounter([
    this.config = const RepCounterConfig(),
    PushupMode mode = PushupMode.normal,
  ]) : _mode = mode,
       _elbowFilter = OneEuroFilter(
         minCutoff: config.minCutoff,
         beta: config.beta,
         dCutoff: config.dCutoff,
       ),
       _bodyFilter = OneEuroFilter(
         minCutoff: config.minCutoff,
         beta: config.beta,
         dCutoff: config.dCutoff,
       ),
       _flareFilter = OneEuroFilter(
         minCutoff: config.minCutoff,
         beta: config.beta,
         dCutoff: config.dCutoff,
       );

  final RepCounterConfig config;
  final OneEuroFilter _elbowFilter;
  final OneEuroFilter _bodyFilter;
  final OneEuroFilter _flareFilter;
  int _flareBadCount = 0;
  int _kneeBadCount = 0;
  bool _flareOk = true;
  bool _kneesMissing = false;
  bool _kneesGoodAtTop = false;
  PushupMode _mode;

  int _reps = 0;
  CounterPhase _phase = CounterPhase.waiting;
  int _armCount = 0;
  bool _bottomReached = false;
  bool _bodyOk = true;
  double _bottomAtMs = 0;
  String? _activeSide;
  double? _invalidSinceMs;
  double? _lastValidAtSeconds;
  double _justCountedAtMs = double.negativeInfinity;
  String _message = 'Get into a plank. Arms straight, hands under shoulders.';
  CounterTone _tone = CounterTone.info;
  CounterUpdate _last = CounterUpdate.initial;
  bool _repCancelled = false;
  double _topArmSpan = 0;
  bool? _lastFullBody;

  CounterUpdate get snapshot => _last;

  /// The current push-up mode.
  PushupMode get mode => _mode;

  /// Switches between normal and knee push-ups. Clears the count.
  void setMode(PushupMode next) {
    if (next == _mode) return;
    _mode = next;
    _reps = 0;
    final message = next == PushupMode.normal
        ? 'Normal push-ups. Keep your knees off the floor.'
        : 'Knee push-ups. Keep your knees on the floor.';
    resetProgress(message: message);
    _last = CounterUpdate(
      reps: 0,
      phase: CounterPhase.waiting,
      visible: false,
      elbowAngle: null,
      bodyAngle: null,
      message: message,
      tone: CounterTone.info,
      formOk: true,
      justCounted: false,
      lostMs: 0,
      upperBodyOnly: false,
    );
  }

  /// Landmark numbers from MediaPipe Pose (33 points).
  static const _left = (
    name: 'left',
    shoulder: 11,
    elbow: 13,
    wrist: 15,
    hip: 23,
    knee: 25,
    ankle: 27,
  );
  static const _right = (
    name: 'right',
    shoulder: 12,
    elbow: 14,
    wrist: 16,
    hip: 24,
    knee: 26,
    ankle: 28,
  );

  /// Clears the rep count and the rep in progress.
  void reset() {
    _reps = 0;
    resetProgress(message: 'Counter reset. Get into a plank.');
    _last = CounterUpdate(
      reps: 0,
      phase: CounterPhase.waiting,
      visible: false,
      elbowAngle: null,
      bodyAngle: null,
      message: 'Counter reset. Get into a plank.',
      tone: CounterTone.info,
      formOk: true,
      justCounted: false,
      lostMs: 0,
      upperBodyOnly: false,
    );
  }

  /// Drops the rep in progress but keeps the count.
  void resetProgress({String? message}) {
    _phase = CounterPhase.waiting;
    _armCount = 0;
    _bottomReached = false;
    _bodyOk = true;
    _flareOk = true;
    _bottomAtMs = 0;
    _activeSide = null;
    _invalidSinceMs = null;
    _lastValidAtSeconds = null;
    _justCountedAtMs = double.negativeInfinity;
    _repCancelled = false;
    _topArmSpan = 0;
    _lastFullBody = null;
    _flareBadCount = 0;
    _kneeBadCount = 0;
    _kneesMissing = false;
    _kneesGoodAtTop = false;
    _elbowFilter.reset();
    _bodyFilter.reset();
    _flareFilter.reset();
    if (message != null) {
      _message = message;
      _tone = CounterTone.info;
    }
  }

  /// Adds one frame. Pass the 33 landmarks of the person, or null when the
  /// model sees no person. [aspectRatio] is frame width divided by height,
  /// so angles are not stretched on wide frames.
  CounterUpdate update(
    List<PosePoint>? landmarks, {
    required double timestampMs,
    double aspectRatio = 1.0,
    List<PosePoint3D>? worldLandmarks,
  }) {
    if (landmarks == null || landmarks.length < 33) {
      return _invalid(
        timestampMs,
        'No person in view. Get into a plank with your shoulders and arms in the frame.',
      );
    }
    final aspect = (aspectRatio.isFinite && aspectRatio > 0.1)
        ? aspectRatio
        : 1.0;
    final hasWorld = worldLandmarks != null && worldLandmarks.length >= 33;
    final left = _readSide(landmarks, _left, aspect, hasWorld);
    final right = _readSide(landmarks, _right, aspect, hasWorld);

    // Prefer a side with the legs in view. Otherwise keep the side we already
    // use, so the chosen arm does not jump between frames.
    _SideReading? chosen;
    if (left != null && right != null) {
      if (left.hasBody != right.hasBody) {
        chosen = left.hasBody ? left : right;
      } else if (_activeSide == 'left') {
        chosen = left;
      } else if (_activeSide == 'right') {
        chosen = right;
      } else {
        chosen = left.minConfidence >= right.minConfidence ? left : right;
      }
    } else {
      chosen = left ?? right;
    }
    // Read the elbow angle from the 3D body points when they exist. The image
    // angle changes with the camera view even when the arm stays still. The
    // image angle is only a fallback when the model has no 3D points.
    double? worldElbow;
    double? worldArmSpan;
    if (hasWorld) {
      final spec = chosen?.name == 'left' ? _left : _right;
      if (chosen != null) {
        worldElbow = angleDegrees3D(
          worldLandmarks[spec.shoulder],
          worldLandmarks[spec.elbow],
          worldLandmarks[spec.wrist],
        );
        final reach = _distance3D(
          worldLandmarks[spec.shoulder],
          worldLandmarks[spec.wrist],
        );
        if (reach > 1e-6) worldArmSpan = reach;
      }
    }
    if (chosen == null || (!chosen.elbowSeen && worldElbow == null)) {
      return _invalid(
        timestampMs,
        'Keep your shoulders, arms and hands in the frame. Move back or add light.',
      );
    }

    _activeSide = chosen.name;
    _invalidSinceMs = null;
    _repCancelled = false;

    final nowSeconds = timestampMs / 1000.0;
    final dt = _lastValidAtSeconds == null
        ? 1 / 30
        : (nowSeconds - _lastValidAtSeconds!).clamp(0.001, 0.25);
    _lastValidAtSeconds = nowSeconds;

    final fullBody = chosen.hasBody;
    final checkBodyLine = fullBody && _mode == PushupMode.normal;
    if (fullBody && _lastFullBody != true) _bodyFilter.reset();
    _lastFullBody = fullBody;

    final elbow = _elbowFilter.filter(worldElbow ?? chosen.elbowAngle, dt);
    final double? body = fullBody
        ? _bodyFilter.filter(chosen.bodyAngle!, dt)
        : null;
    // The 3D shoulder-to-hand reach does not depend on the camera view, so it
    // tells how far the chest has dropped even from a front camera.
    final armSpan = worldArmSpan ?? chosen.armSpan;

    // In upper-body mode, the shoulder-to-hand reach tells how far the chest
    // has dropped, even when the camera looks from the front and the elbow
    // angle is foreshortened.
    final bool isTop;
    final bool isBottom;
    if (fullBody || _topArmSpan <= 0) {
      isTop = elbow >= config.upAngle;
      isBottom = elbow <= config.downAngle;
    } else {
      final reach = armSpan / _topArmSpan;
      isTop = elbow >= config.upAngle && reach >= config.topArmRatio;
      isBottom = elbow <= config.downAngle || reach <= config.bottomArmRatio;
    }

    // Knee check: how high the knees sit above the hands, as a share of the
    // shoulder-to-hand reach. Near 0 = knees on the floor (knee push-up).
    // Near 1 = knees lifted (normal plank). Both knees are checked, because in
    // a side view one knee hides behind the other, and the arm side the
    // counter picked may be the hidden one. The knee the model sees best wins.
    double? kneeRatio;
    double? kneeBend;
    var bestKneeConfidence = -1.0;
    for (final side in const [_left, _right]) {
      final reading = _kneeLift(landmarks, worldLandmarks, side);
      if (reading == null) continue;
      final confidence = landmarks[side.knee].visibility;
      if (confidence > bestKneeConfidence) {
        bestKneeConfidence = confidence;
        kneeRatio = reading.lift;
        kneeBend = reading.bend;
      }
    }
    final kneesNotSeen = _mode == PushupMode.normal && kneeRatio == null;
    _kneesMissing = kneesNotSeen;
    final kneeLineBent =
        _mode == PushupMode.normal &&
        kneeBend != null &&
        kneeBend < config.kneeStraightAngle;
    final kneesOnFloor =
        _mode == PushupMode.normal &&
        kneeRatio != null &&
        (kneeRatio <= config.kneeOnFloorRatio || kneeLineBent);
    final kneesLifted =
        _mode == PushupMode.knees &&
        kneeRatio != null &&
        kneeRatio >= config.kneeLiftedRatio;
    // Normal mode needs the knees in view and off the floor at the top, before
    // the rep starts. Once the top check passed, the upper body can hide the
    // knees while lowering, so a hidden knee mid-rep must not spoil the rep.
    // Knee mode still counts when the knees are out of view.
    // The knee check runs only before the plank starts. Mid-rep the knees can
    // hide behind the arms or read low when the chest drops. A warning there
    // would stop the person in the middle of a rep, so the counter waits for
    // them to finish the rep instead.
    final kneePostureBad = kneesOnFloor || kneesLifted;
    final kneeMissingBad = kneesNotSeen && !_kneesGoodAtTop;
    final kneeBad =
        _phase == CounterPhase.waiting && (kneePostureBad || kneeMissingBad);
    _kneeBadCount = kneeBad ? _kneeBadCount + 1 : 0;
    final kneeWrong = _kneeBadCount >= config.kneeFrames;

    // Elbow flare: the angle between the upper arm and the torso in 3D. The
    // check runs only while the elbows are bent. At the top of the plank the
    // arm is straight down, so the angle is near 90 degrees for everyone.
    // Both arms are checked and the wider angle wins, so a flared arm still
    // shows up when the other arm is hidden or reads small. The angle must
    // stay too wide for a few frames, so one noisy frame does not spoil the rep.
    double? flare;
    final bentForFlare =
        elbow <= config.flareBendAngle ||
        (_topArmSpan > 0 && armSpan / _topArmSpan <= config.flareBendReach);
    if (bentForFlare && worldLandmarks != null && worldLandmarks.length >= 33) {
      double? widest;
      for (final side in const [_left, _right]) {
        if (landmarks[side.shoulder].visibility < config.minVisibility) {
          continue;
        }
        if (landmarks[side.elbow].visibility < config.minVisibility) continue;
        final raw = _flareAngle(
          worldLandmarks[side.shoulder],
          worldLandmarks[side.elbow],
          worldLandmarks[side.hip],
        );
        if (raw == null) continue;
        if (widest == null || raw > widest) widest = raw;
      }
      if (widest != null) {
        flare = _flareFilter.filter(widest, dt);
        if (_phase != CounterPhase.waiting && flare > config.maxElbowFlare) {
          _flareBadCount++;
          if (_flareBadCount >= config.flareFrames) _flareOk = false;
        } else {
          _flareBadCount = 0;
        }
      }
    } else {
      // Start each descent with a fresh reading. A wide angle from the last rep
      // must not carry over and spoil the next one.
      _flareFilter.reset();
      _flareBadCount = 0;
    }

    if (_phase == CounterPhase.waiting) {
      if (kneeWrong && kneesNotSeen) {
        _armCount = 0;
        _say(_kneeMessage(), CounterTone.warn);
      } else if (checkBodyLine && body! < config.straightAngle) {
        _armCount = 0;
        _say('Straighten your hips and back.', CounterTone.warn);
      } else if (isTop && kneeWrong) {
        _armCount = 0;
        _say(_kneeMessage(), CounterTone.warn);
      } else if (isTop) {
        _armCount++;
        if (_armCount >= config.armFrames) {
          _armAtTop(armSpan);
          _say('Plank is good. Lower your chest.', CounterTone.info);
        }
      } else {
        _armCount = 0;
        _say(
          'Get into a plank. Arms straight, hands under shoulders.',
          CounterTone.info,
        );
      }
    } else if (_phase == CounterPhase.up) {
      if (isTop) {
        if (checkBodyLine && body! < config.straightAngle) {
          _armCount = 0;
          _bodyOk = false;
          _say('Straighten your hips and back.', CounterTone.warn);
        } else {
          _armCount++;
          if (_armCount >= config.armFrames) {
            // Keep the top reach from the start of the rep. Measuring it
            // again here would follow the arm down and hide the descent.
            _armAtTop(armSpan, calibrate: false);
            _say('Plank is good. Lower your chest.', CounterTone.info);
          }
        }
      } else {
        _armCount = 0;
        if (checkBodyLine && body! < config.straightAngle) _bodyOk = false;
        if (!isBottom) {
          if (_formOk) {
            _say('Go lower. Bend your elbows more.', CounterTone.info);
          } else {
            _say('${_reasonText()} This rep will not count.', CounterTone.bad);
          }
        } else {
          _phase = CounterPhase.down;
          _bottomReached = true;
          _bottomAtMs = timestampMs;
          if (_formOk) {
            _say('Good depth. Push up.', CounterTone.good);
          } else {
            _say('${_reasonText()} This rep will not count.', CounterTone.bad);
          }
        }
      }
    } else {
      // Down: wait for the arms to straighten again.
      if (checkBodyLine && body! < config.straightAngle) _bodyOk = false;
      if (isTop) {
        final tookMs = timestampMs - _bottomAtMs;
        if (_bottomReached && _formOk && tookMs >= config.minRepMs) {
          _reps++;
          _justCountedAtMs = timestampMs;
          _say('Rep counted!', CounterTone.good);
        } else if (!_formOk) {
          _say('${_reasonText()} Rep not counted.', CounterTone.bad);
        } else if (tookMs < config.minRepMs) {
          _say('Too fast. Rep not counted.', CounterTone.warn);
        } else {
          _say('Rep not counted. Go lower next time.', CounterTone.warn);
        }
        _phase = CounterPhase.up;
        _armCount = 0;
        _bodyOk = true;
        _bottomReached = false;
        _bottomAtMs = 0;
        _flareOk = true;
        _kneesGoodAtTop = false;
        _flareBadCount = 0;
        _kneeBadCount = 0;
        _topArmSpan = armSpan;
      } else if (!isBottom) {
        if (_formOk) {
          _say('Push all the way up. Straighten your arms.', CounterTone.info);
        } else {
          _say('${_reasonText()} This rep will not count.', CounterTone.bad);
        }
      } else {
        if (_formOk) {
          _say('Good depth. Push up.', CounterTone.good);
        } else {
          _say('${_reasonText()} This rep will not count.', CounterTone.bad);
        }
      }
    }

    final sinceCount = timestampMs - _justCountedAtMs;
    final justCounted = sinceCount >= 0 && sinceCount < 700;
    _last = CounterUpdate(
      reps: _reps,
      phase: _phase,
      visible: true,
      elbowAngle: elbow,
      bodyAngle: body,
      message: justCounted ? 'Rep counted!' : _message,
      tone: justCounted ? CounterTone.good : _tone,
      formOk: _formOk,
      justCounted: justCounted,
      lostMs: 0,
      upperBodyOnly: !fullBody,
      elbowFlare: flare,
      kneeLift: kneeRatio,
    );
    return _last;
  }

  bool get _formOk => _bodyOk && _flareOk;

  double _distance3D(PosePoint3D a, PosePoint3D b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    final dz = a.z - b.z;
    return math.sqrt(dx * dx + dy * dy + dz * dz);
  }

  /// How high one knee sits above that side's hand, as a share of the
  /// shoulder-to-hand reach, plus the 3D angle at the hip between the shoulder
  /// and the knee when the 3D points exist. Near 0 lift means the knee is on
  /// the floor. A bent hip angle (well below 180) means the knee drops below
  /// the body line, as in a knee push-up. Null when the model does not see the
  /// knee, or when the arm is too short to compare.
  ///
  /// The 3D body points do not depend on the camera angle, so they win when
  /// present. The image points can read a lifted knee as low when the camera
  /// sits near the floor or looks from the side. The image points are only a
  /// fallback when the model has no 3D points.
  ({double lift, double? bend})? _kneeLift(
    List<PosePoint> landmarks,
    List<PosePoint3D>? world,
    ({
      String name,
      int shoulder,
      int elbow,
      int wrist,
      int hip,
      int knee,
      int ankle,
    })
    spec,
  ) {
    final knee = landmarks[spec.knee];
    if (!knee.x.isFinite || !knee.y.isFinite) return null;
    if (knee.visibility < config.minKneeVisibility) return null;
    // A knee often sits right at the frame edge, so allow a small margin.
    const margin = 0.1;
    if (knee.x < -margin || knee.x > 1 + margin) return null;
    if (knee.y < -margin || knee.y > 1 + margin) return null;

    double? imageLift;
    final shoulder = landmarks[spec.shoulder];
    final wrist = landmarks[spec.wrist];
    final armVisible =
        shoulder.visibility >= config.minVisibility &&
        wrist.visibility >= config.minVisibility &&
        shoulder.x >= 0 &&
        shoulder.x <= 1 &&
        shoulder.y >= 0 &&
        shoulder.y <= 1 &&
        wrist.x >= 0 &&
        wrist.x <= 1 &&
        wrist.y >= 0 &&
        wrist.y <= 1;
    if (armVisible) {
      final armSpan = math.sqrt(
        (shoulder.x - wrist.x) * (shoulder.x - wrist.x) +
            (shoulder.y - wrist.y) * (shoulder.y - wrist.y),
      );
      if (armSpan > 1e-6) imageLift = (wrist.y - knee.y) / armSpan;
    }

    double? worldLift;
    double? worldBend;
    if (world != null && world.length >= 33) {
      final arm = _distance3D(world[spec.shoulder], world[spec.wrist]);
      if (arm > 1e-6) {
        worldLift = (world[spec.wrist].y - world[spec.knee].y) / arm;
      }
      if (landmarks[spec.hip].visibility >= config.minVisibility) {
        worldBend = angleDegrees3D(
          world[spec.shoulder],
          world[spec.hip],
          world[spec.knee],
        );
      }
    }

    if (worldLift != null) return (lift: worldLift, bend: worldBend);
    return imageLift == null ? null : (lift: imageLift, bend: null);
  }

  /// Angle in degrees between the upper arm (shoulder to elbow) and the torso
  /// axis (hip to shoulder). Null when the points overlap.
  double? _flareAngle(
    PosePoint3D shoulder,
    PosePoint3D elbow,
    PosePoint3D hip,
  ) {
    final ax = hip.x - shoulder.x;
    final ay = hip.y - shoulder.y;
    final az = hip.z - shoulder.z;
    final bx = elbow.x - shoulder.x;
    final by = elbow.y - shoulder.y;
    final bz = elbow.z - shoulder.z;
    final magnitude = math.sqrt(
      (ax * ax + ay * ay + az * az) * (bx * bx + by * by + bz * bz),
    );
    if (!(magnitude > 1e-9)) return null;
    final cosine = ((ax * bx + ay * by + az * bz) / magnitude).clamp(-1.0, 1.0);
    return math.acos(cosine) * 180 / math.pi;
  }

  void _armAtTop(double armSpan, {bool calibrate = true}) {
    _phase = CounterPhase.up;
    _armCount = 0;
    _bottomReached = false;
    _bottomAtMs = 0;
    _bodyOk = true;
    _flareOk = true;
    _kneesGoodAtTop = true;
    _flareBadCount = 0;
    _kneeBadCount = 0;
    if (calibrate) _topArmSpan = armSpan;
  }

  void _say(String message, CounterTone tone) {
    _message = message;
    _tone = tone;
  }

  String _reasonText() {
    final parts = <String>[
      if (!_bodyOk) 'Keep your body straight.',
      if (!_flareOk) 'Keep your elbows closer to your body.',
    ];
    return parts.isEmpty ? '' : parts.join(' ');
  }

  String _kneeMessage() {
    if (_mode == PushupMode.normal) {
      if (_kneesMissing) {
        return 'Move back or tilt the camera so your knees are in view. Normal push-ups need to see your knees.';
      }
      return 'Your knees are on the floor. That is a knee push-up, not a normal push-up. Switch to Knee push-ups, or lift your knees.';
    }
    return 'Your knees are off the floor. That is a normal push-up, not a knee push-up. Switch to Normal push-ups, or put your knees down.';
  }

  CounterUpdate _invalid(double timestampMs, String message) {
    _invalidSinceMs ??= timestampMs;
    final lostMs = timestampMs - _invalidSinceMs!;
    final wasInProgress = _phase != CounterPhase.waiting;
    final cancelNow = lostMs >= config.dropoutCancelMs && wasInProgress;
    if (cancelNow) {
      _phase = CounterPhase.waiting;
      _armCount = 0;
      _bottomReached = false;
      _bodyOk = true;
      _flareOk = true;
      _bottomAtMs = 0;
      _activeSide = null;
      _lastValidAtSeconds = null;
      _repCancelled = true;
      _topArmSpan = 0;
      _lastFullBody = null;
      _flareBadCount = 0;
      _kneeBadCount = 0;
      _kneesMissing = false;
      _kneesGoodAtTop = false;
      _elbowFilter.reset();
      _bodyFilter.reset();
      _flareFilter.reset();
    } else if (lostMs >= config.dropoutCancelMs) {
      _armCount = 0;
    }

    // During a rep, a short loss of view is normal: the arms drop out of frame
    // at the bottom, or the knees hide behind the body. Do not show a new
    // warning. Hold the last message and wait for the person to come back up.
    final waitingInRep = wasInProgress && !_repCancelled;
    final String text;
    if (_repCancelled) {
      text = 'Rep cancelled. Get back into a plank.';
    } else if (waitingInRep) {
      text = _message;
    } else {
      text = message;
    }

    _last = CounterUpdate(
      reps: _reps,
      phase: _phase,
      visible: false,
      elbowAngle: null,
      bodyAngle: null,
      message: text,
      tone: waitingInRep ? _tone : CounterTone.warn,
      formOk: _formOk,
      justCounted: false,
      lostMs: lostMs,
      upperBodyOnly: false,
    );
    return _last;
  }

  _SideReading? _readSide(
    List<PosePoint> landmarks,
    ({
      String name,
      int shoulder,
      int elbow,
      int wrist,
      int hip,
      int knee,
      int ankle,
    })
    spec,
    double aspect,
    bool hasWorld,
  ) {
    // A shoulder, elbow or hand can sit a little outside the frame edge at the
    // bottom of a rep. Allow a margin instead of dropping the frame.
    final margin = config.edgeMargin + 0.2;
    bool inFrame(PosePoint point) {
      return point.x.isFinite &&
          point.y.isFinite &&
          point.x >= -margin &&
          point.x <= 1 + margin &&
          point.y >= -margin &&
          point.y <= 1 + margin;
    }

    bool usable(PosePoint point) =>
        inFrame(point) && point.visibility >= config.minVisibility;

    final shoulderPoint = landmarks[spec.shoulder];
    final wristPoint = landmarks[spec.wrist];
    final elbowPoint = landmarks[spec.elbow];
    if (!usable(shoulderPoint) || !usable(wristPoint)) return null;
    final elbowSeen = usable(elbowPoint);
    // Without the 3D points, the elbow point is needed to measure the angle.
    if (!elbowSeen && !hasWorld) return null;

    var coreVisibility = math.min(
      shoulderPoint.visibility,
      wristPoint.visibility,
    );
    if (elbowSeen) {
      coreVisibility = math.min(coreVisibility, elbowPoint.visibility);
    }

    PosePoint scaled(int index) {
      final p = landmarks[index];
      return PosePoint(x: p.x * aspect, y: p.y, visibility: p.visibility);
    }

    final shoulder = scaled(spec.shoulder);
    final wrist = scaled(spec.wrist);

    var hasBody = true;
    for (final index in [spec.hip, spec.ankle]) {
      final point = landmarks[index];
      if (!usable(point)) {
        hasBody = false;
        break;
      }
    }
    double? bodyAngle;
    if (hasBody) {
      final hip = scaled(spec.hip);
      final ankle = scaled(spec.ankle);
      bodyAngle = angleDegrees(shoulder, hip, ankle);
    }

    final armSpan = math.sqrt(
      (shoulder.x - wrist.x) * (shoulder.x - wrist.x) +
          (shoulder.y - wrist.y) * (shoulder.y - wrist.y),
    );
    final elbowAngle = elbowSeen
        ? angleDegrees(shoulder, scaled(spec.elbow), wrist)
        : 0.0;
    return _SideReading(
      name: spec.name,
      minConfidence: coreVisibility,
      elbowAngle: elbowAngle,
      bodyAngle: bodyAngle,
      hasBody: hasBody,
      armSpan: armSpan,
      elbowSeen: elbowSeen,
    );
  }
}
