import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:pushup_proto/rep_counter.dart';

const _aspect = 1.0;

/// Builds a side-view skeleton. In height units, the elbow stays at a fixed
/// point, the wrist is on the floor below it, and the shoulder moves on a
/// circle as the elbow angle changes. The body extends left from the shoulder.
List<PosePoint> pose({
  required double elbowDeg,
  double bodySag = 0.0,
  double wristShift = 0.0,
  double wristShiftY = 0.0,
  double visibility = 0.94,
  bool rightSide = true,
  double aspect = _aspect,
  bool legsVisible = true,
  double armScale = 1.0,
  bool bothArms = false,
}) {
  final points = List.generate(
    33,
    (_) => const PosePoint(x: 0.5, y: 0.5, visibility: 0.05),
  );
  const upperArm = 0.08;
  final theta = elbowDeg * math.pi / 180;
  const elbowX = 0.62;
  const elbowY = 0.56;
  final wristY = 0.66 + wristShiftY;
  final wristX = elbowX + wristShift;
  var shoulderX = elbowX - upperArm * math.sin(theta);
  var shoulderY = elbowY + upperArm * math.cos(theta);
  var scaledElbowX = elbowX;
  var scaledElbowY = elbowY;
  if (armScale != 1.0) {
    // Shrink the arm toward the wrist. The elbow angle stays the same, but
    // the shoulder-to-hand reach gets shorter, as in a front camera view.
    scaledElbowX = wristX + (elbowX - wristX) * armScale;
    scaledElbowY = wristY + (elbowY - wristY) * armScale;
    shoulderX = wristX + (shoulderX - wristX) * armScale;
    shoulderY = wristY + (shoulderY - wristY) * armScale;
  }
  final hipX = shoulderX - 0.18;
  final hipY = shoulderY + bodySag;
  final ankleX = shoulderX - 0.40;
  final ankleY = shoulderY;

  PosePoint p(double x, double y) =>
      PosePoint(x: x / aspect, y: y, visibility: visibility);

  if (rightSide) {
    points[12] = p(shoulderX, shoulderY);
    points[14] = p(scaledElbowX, scaledElbowY);
    points[16] = p(wristX, wristY);
    if (legsVisible) {
      points[24] = p(hipX, hipY);
      points[28] = p(ankleX, ankleY);
      points[26] = p(shoulderX - 0.29, shoulderY);
    }
  } else {
    points[11] = p(shoulderX, shoulderY);
    points[13] = p(scaledElbowX, scaledElbowY);
    points[15] = p(wristX, wristY);
    if (legsVisible) {
      points[23] = p(hipX, hipY);
      points[27] = p(ankleX, ankleY);
      points[25] = p(shoulderX - 0.29, shoulderY);
    }
  }
  if (bothArms) {
    final otherShoulder = rightSide ? 11 : 12;
    final otherElbow = rightSide ? 13 : 14;
    final otherWrist = rightSide ? 15 : 16;
    points[otherShoulder] = p(shoulderX, shoulderY);
    points[otherElbow] = p(scaledElbowX, scaledElbowY);
    points[otherWrist] = p(wristX, wristY);
  }
  return points;
}

/// Builds 3D world body points in meters, with y down. The wrist sits on the
/// floor at y = 0 and the shoulder sits above it. The elbow angle sets the
/// shoulder height. The upper arm makes [flareDeg] degrees with the torso,
/// which runs from the shoulder to the hip along -x. The knee sits at the
/// wanted height above the hand, as a share of the arm reach, so a high knee
/// ratio puts the knee near the body line (a normal plank) and a low ratio
/// drops it below the body line (a knee push-up).
List<PosePoint3D> worldPose({
  required double flareDeg,
  double elbowDeg = 170,
  bool rightSide = true,
  double kneeRatio = 0.95,
  double? otherFlareDeg,
}) {
  const l1 = 0.27; // upper arm
  const l2 = 0.29; // forearm
  final points = List.generate(33, (_) => const PosePoint3D(x: 0, y: 0, z: 0));
  final e = elbowDeg * math.pi / 180;
  // Shoulder-to-wrist distance from the elbow angle.
  final d = math.sqrt(l1 * l1 + l2 * l2 - 2 * l1 * l2 * math.cos(e));
  final shoulder = PosePoint3D(x: 0, y: -d, z: 0);
  const wrist = PosePoint3D(x: 0, y: 0, z: 0);
  // Angle at the shoulder between the vertical arm line and the upper arm.
  final cosA = ((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)).clamp(-1.0, 1.0);
  final sinA = math.sin(math.acos(cosA));
  PosePoint3D elbowFor(double flare) {
    final f = flare * math.pi / 180;
    if (sinA < 1e-6) {
      return PosePoint3D(x: 0, y: shoulder.y + l1, z: 0);
    }
    final cosPsi = (math.cos(f) / sinA).clamp(-1.0, 1.0);
    final sinPsi = math.sqrt(1 - cosPsi * cosPsi);
    return PosePoint3D(
      x: shoulder.x - l1 * sinA * cosPsi,
      y: shoulder.y + l1 * cosA,
      z: l1 * sinA * sinPsi,
    );
  }
  final elbow = elbowFor(flareDeg);
  final hip = PosePoint3D(x: shoulder.x - 0.4, y: shoulder.y, z: 0);
  final ankle = PosePoint3D(x: shoulder.x - 1.1, y: shoulder.y, z: 0);
  final knee = PosePoint3D(
    x: shoulder.x - 0.7,
    y: wrist.y - d * kneeRatio,
    z: 0,
  );
  if (rightSide) {
    points[12] = shoulder;
    points[14] = elbow;
    points[16] = wrist;
    points[24] = hip;
    points[28] = ankle;
    points[26] = knee;
  } else {
    points[11] = shoulder;
    points[13] = elbow;
    points[15] = wrist;
    points[23] = hip;
    points[27] = ankle;
    points[25] = knee;
  }
  if (otherFlareDeg != null) {
    final otherElbow = elbowFor(otherFlareDeg);
    if (rightSide) {
      points[11] = shoulder;
      points[13] = otherElbow;
      points[15] = wrist;
      points[23] = hip;
      points[27] = ankle;
    } else {
      points[12] = shoulder;
      points[14] = otherElbow;
      points[16] = wrist;
      points[24] = hip;
      points[28] = ankle;
    }
  }
  return points;
}

class Sim {
  Sim({
    RepCounterConfig config = const RepCounterConfig(),
    this.rightSide = true,
    this.aspect = _aspect,
    this.legsVisible = true,
    this.flareDeg,
    this.kneeRatio,
    this.otherFlareDeg,
    this.bothArmsVisible = false,
  }) : counter = PushupRepCounter(config);

  final PushupRepCounter counter;
  final bool rightSide;
  final double aspect;
  final bool legsVisible;

  /// When set, every frame also gets 3D world body points with this upper-arm
  /// flare angle while the elbows are bent. At the top of a rep the upper arm
  /// is straight down, so the flare there is 90 degrees.
  double? flareDeg;

  /// Flare angle for the arm on the other side of the body.
  double? otherFlareDeg;

  /// When true, the image points show both arms, as in a front view.
  bool bothArmsVisible;

  /// When set, the world landmarks carry knees at this height ratio. Near 0
  /// means knees on the floor, near 1 means knees lifted.
  double? kneeRatio;

  /// Runs on every image pose before the counter sees it. Tests use it to hide
  /// or move one body point.
  List<PosePoint> Function(List<PosePoint> points)? patch;
  final List<CounterUpdate> updates = [];
  double _t = 0;
  double _currentElbow = 170;
  List<PosePoint>? _last;

  CounterUpdate step([List<PosePoint>? next]) {
    _t += 33;
    if (next != null) _last = next;
    final flare = flareDeg;
    final kr = kneeRatio;
    final other = otherFlareDeg;
    final world = (flare == null && kr == null && other == null)
        ? null
        : worldPose(
            flareDeg: _currentElbow >= 150 ? 90 : (flare ?? 45),
            elbowDeg: _currentElbow,
            rightSide: rightSide,
            kneeRatio: kr ?? 0.95,
            otherFlareDeg: other == null
                ? null
                : (_currentElbow >= 150 ? 90 : other),
          );
    final update = counter.update(
      _last,
      timestampMs: _t,
      aspectRatio: aspect,
      worldLandmarks: world,
    );
    updates.add(update);
    return update;
  }

  CounterUpdate hold(List<PosePoint> p, int frames) {
    late CounterUpdate last;
    for (var i = 0; i < frames; i++) {
      last = step(p);
    }
    return last;
  }

  List<PosePoint> _pose({
    required double elbowDeg,
    double bodySag = 0.0,
    double wristShift = 0.0,
    double wristShiftY = 0.0,
    double visibility = 0.94,
    double armScale = 1.0,
  }) {
    _currentElbow = elbowDeg;
    final points = pose(
      elbowDeg: elbowDeg,
      bodySag: bodySag,
      wristShift: wristShift,
      wristShiftY: wristShiftY,
      visibility: visibility,
      rightSide: rightSide,
      aspect: aspect,
      legsVisible: legsVisible,
      armScale: armScale,
      bothArms: bothArmsVisible,
    );
    final patch = this.patch;
    return patch == null ? points : patch(points);
  }

  void ramp({
    required double from,
    required double to,
    required int frames,
    double bodySag = 0.0,
    double wristShift = 0.0,
    double wristShiftY = 0.0,
  }) {
    for (var i = 1; i <= frames; i++) {
      final t = i / frames;
      step(
        _pose(
          elbowDeg: from + (to - from) * t,
          bodySag: bodySag,
          wristShift: wristShift,
          wristShiftY: wristShiftY,
        ),
      );
    }
  }

  CounterUpdate doRep({
    double top = 170,
    double bottom = 80,
    double bodySag = 0.0,
    double wristShift = 0.0,
  }) {
    hold(_pose(elbowDeg: top, bodySag: bodySag, wristShift: wristShift), 8);
    ramp(
      from: top,
      to: bottom,
      frames: 12,
      bodySag: bodySag,
      wristShift: wristShift,
    );
    hold(_pose(elbowDeg: bottom, bodySag: bodySag, wristShift: wristShift), 4);
    ramp(
      from: bottom,
      to: top,
      frames: 12,
      bodySag: bodySag,
      wristShift: wristShift,
    );
    return hold(
      _pose(elbowDeg: top, bodySag: bodySag, wristShift: wristShift),
      8,
    );
  }

  CounterUpdate loseBody(int frames) {
    late CounterUpdate last;
    for (var i = 0; i < frames; i++) {
      _t += 33;
      last = counter.update(null, timestampMs: _t, aspectRatio: aspect);
      updates.add(last);
    }
    return last;
  }

  CounterUpdate hidePose(List<PosePoint> p) => step(p);
}

void main() {
  test('angleDegrees measures a right angle and a straight line', () {
    const b = PosePoint(x: 0, y: 0);
    expect(
      angleDegrees(const PosePoint(x: 0, y: 1), b, const PosePoint(x: 1, y: 0)),
      closeTo(90, 0.001),
    );
    expect(
      angleDegrees(
        const PosePoint(x: 0, y: 1),
        b,
        const PosePoint(x: 0, y: -1),
      ),
      closeTo(180, 0.001),
    );
  });

  test('counts one clean rep', () {
    final sim = Sim();
    final result = sim.doRep();
    expect(result.reps, 1);
    expect(result.phase, CounterPhase.up);
  });

  test('counts three clean reps in a row', () {
    final sim = Sim();
    sim.doRep();
    sim.doRep();
    final result = sim.doRep();
    expect(result.reps, 3);
  });

  test('counts reps from the left side too', () {
    final sim = Sim(rightSide: false);
    final result = sim.doRep();
    expect(result.reps, 1);
  });

  test('counts a rep from the 3D elbow bend when the image arm looks straight', () {
    // A front camera can flatten a bent arm into a straight line in 2D.
    // The 3D body points still show the real elbow angle.
    final counter = PushupRepCounter();
    var t = 0.0;
    CounterUpdate send(double elbowDeg) {
      t += 50;
      return counter.update(
        pose(elbowDeg: 170),
        timestampMs: t,
        worldLandmarks: worldPose(
          flareDeg: 45,
          elbowDeg: elbowDeg,
          kneeRatio: 0.95,
        ),
      );
    }

    for (var i = 0; i < 8; i++) {
      send(170);
    }
    for (var i = 1; i <= 12; i++) {
      send(170 - 90 * (i / 12));
    }
    for (var i = 0; i < 4; i++) {
      send(80);
    }
    for (var i = 1; i <= 12; i++) {
      send(80 + 90 * (i / 12));
    }
    late CounterUpdate result;
    for (var i = 0; i < 8; i++) {
      result = send(170);
    }
    expect(result.reps, 1);
  });

  test('arms with moderate confidence still count', () {
    final sim = Sim();
    sim.hold(sim._pose(elbowDeg: 170, visibility: 0.35), 10);
    for (var i = 1; i <= 12; i++) {
      sim.step(
        sim._pose(elbowDeg: 170 - 90 * (i / 12), visibility: 0.35),
      );
    }
    sim.hold(sim._pose(elbowDeg: 80, visibility: 0.35), 4);
    for (var i = 1; i <= 12; i++) {
      sim.step(
        sim._pose(elbowDeg: 80 + 90 * (i / 12), visibility: 0.35),
      );
    }
    final result = sim.hold(
      sim._pose(elbowDeg: 170, visibility: 0.35),
      8,
    );
    expect(result.reps, 1);
  });

  test('does not count a half rep', () {
    final sim = Sim();
    sim.hold(sim._pose(elbowDeg: 170), 10);
    sim.ramp(from: 170, to: 125, frames: 12);
    sim.hold(sim._pose(elbowDeg: 125), 4);
    sim.ramp(from: 125, to: 170, frames: 12);
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 0);
    expect(result.phase, CounterPhase.up);
  });

  test('does not count small jitter or hovering between the angle limits', () {
    final sim = Sim();
    sim.hold(sim._pose(elbowDeg: 170), 10);
    for (var i = 0; i < 15; i++) {
      sim.step(sim._pose(elbowDeg: 150));
      sim.step(sim._pose(elbowDeg: 170));
    }
    sim.ramp(from: 170, to: 110, frames: 10);
    sim.hold(sim._pose(elbowDeg: 110), 30);
    sim.ramp(from: 110, to: 170, frames: 10);
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 0);
  });

  test('counts once when the bottom is held for a long time', () {
    final sim = Sim();
    sim.hold(sim._pose(elbowDeg: 170), 10);
    sim.ramp(from: 170, to: 80, frames: 12);
    final atBottom = sim.hold(sim._pose(elbowDeg: 80), 40);
    expect(atBottom.phase, CounterPhase.down);
    expect(atBottom.reps, 0);
    sim.ramp(from: 80, to: 170, frames: 12);
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 1);
  });

  test(
    'does not count a rep when the body bends mid-rep, then counts a clean one',
    () {
      final sim = Sim();
      sim.hold(sim._pose(elbowDeg: 170), 10);
      sim.ramp(from: 170, to: 80, frames: 12, bodySag: 0.09);
      sim.hold(sim._pose(elbowDeg: 80, bodySag: 0.09), 4);
      sim.ramp(from: 80, to: 170, frames: 12, bodySag: 0.09);
      sim.hold(sim._pose(elbowDeg: 170, bodySag: 0.09), 4);
      expect(sim.counter.snapshot.reps, 0);
      expect(
        sim.updates.any((u) => u.message.contains('body straight')),
        isTrue,
      );
      sim.hold(sim._pose(elbowDeg: 170), 8);
      final good = sim.doRep();
      expect(good.reps, 1);
    },
  );

  test('wrist movement while lowering does not block the rep', () {
    final sim = Sim();
    sim.hold(sim._pose(elbowDeg: 170), 10);
    sim.ramp(from: 170, to: 80, frames: 12);
    sim.hold(sim._pose(elbowDeg: 80), 4);
    // A guessed or wobbling wrist at the bottom must not spoil the rep.
    sim.hold(sim._pose(elbowDeg: 80, wristShift: -0.30), 14);
    sim.ramp(from: 80, to: 170, frames: 12);
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 1);
    expect(sim.updates.any((u) => u.message.contains('hands still')), isFalse);
  });

  test('small wrist jitter while the arms bend does not spoil the rep', () {
    final sim = Sim();
    sim.hold(sim._pose(elbowDeg: 170), 10);
    final wobble = [0.03, -0.02, 0.04, 0.0, -0.03, 0.02];
    for (var i = 0; i < 12; i++) {
      sim.step(
        sim._pose(
          elbowDeg: 170 - (90 * (i + 1) / 12),
          wristShift: wobble[i % wobble.length],
        ),
      );
    }
    sim.hold(sim._pose(elbowDeg: 80), 6);
    for (var i = 0; i < 12; i++) {
      sim.step(
        sim._pose(
          elbowDeg: 80 + (90 * (i + 1) / 12),
          wristShift: wobble[i % wobble.length],
        ),
      );
    }
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 1);
    expect(sim.updates.any((u) => u.formOk == false), isFalse);
  });

  test('one short wrist jump does not spoil the rep', () {
    final sim = Sim();
    sim.hold(sim._pose(elbowDeg: 170), 10);
    for (var i = 0; i < 12; i++) {
      // A two-frame pose glitch in the middle of the descent.
      final shift = (i == 5 || i == 6) ? 0.2 : 0.0;
      sim.step(
        sim._pose(elbowDeg: 170 - (90 * (i + 1) / 12), wristShift: shift),
      );
    }
    sim.hold(sim._pose(elbowDeg: 80), 6);
    for (var i = 0; i < 12; i++) {
      sim.step(sim._pose(elbowDeg: 80 + (90 * (i + 1) / 12)));
    }
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 1);
  });

  test('rejects a rep that is faster than the minimum time', () {
    final slowConfig = Sim(config: const RepCounterConfig(minRepMs: 1000));
    final rejected = slowConfig.doRep();
    expect(rejected.reps, 0);
    expect(
      slowConfig.updates.any((u) => u.message.contains('Too fast')),
      isTrue,
    );

    final normal = Sim();
    expect(normal.doRep().reps, 1);
  });

  test('a short loss of view does not cancel the rep', () {
    final sim = Sim();
    sim.hold(sim._pose(elbowDeg: 170), 10);
    sim.ramp(from: 170, to: 80, frames: 12);
    sim.hold(sim._pose(elbowDeg: 80), 3);
    sim.loseBody(3);
    sim.hold(sim._pose(elbowDeg: 80), 3);
    sim.ramp(from: 80, to: 170, frames: 12);
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 1);
  });

  test('a long loss of view cancels the rep in progress', () {
    final sim = Sim();
    sim.hold(sim._pose(elbowDeg: 170), 10);
    sim.ramp(from: 170, to: 80, frames: 12);
    sim.hold(sim._pose(elbowDeg: 80), 3);
    final lost = sim.loseBody(140);
    expect(lost.visible, isFalse);
    expect(lost.phase, CounterPhase.waiting);
    expect(lost.message, contains('cancelled'));
    // Coming back up from the bottom does not count as a rep.
    sim.ramp(from: 80, to: 170, frames: 12);
    final afterReturn = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(afterReturn.reps, 0);
    // A fresh rep counts.
    final fresh = sim.doRep();
    expect(fresh.reps, 1);
  });

  test('low confidence points count as not visible', () {
    final sim = Sim();
    final result = sim.hold(sim._pose(elbowDeg: 170, visibility: 0.2), 10);
    expect(result.visible, isFalse);
    expect(result.reps, 0);
    expect(result.message, contains('shoulders'));
  });

  test(
    'a shoulder, elbow or wrist outside the frame counts as not visible',
    () {
      final sim = Sim();
      final points = sim._pose(elbowDeg: 170);
      points[16] = const PosePoint(x: 1.3, y: 0.5, visibility: 0.95);
      final result = sim.hidePose(points);
      expect(result.visible, isFalse);
      expect(result.reps, 0);
    },
  );

  test('normal mode needs the knees in view (upper-body mode is off)', () {
    final sim = Sim(legsVisible: false);
    final result = sim.doRep();
    expect(result.reps, 0);
    expect(result.upperBodyOnly, isTrue);
    expect(sim.updates.any((u) => u.message.contains('knees are in view')), isTrue);
  });

  test('knee mode counts reps when the legs are out of view (upper-body mode)', () {
    final sim = Sim(legsVisible: false);
    sim.counter.setMode(PushupMode.knees);
    final result = sim.doRep();
    expect(result.reps, 1);
    expect(result.visible, isTrue);
    expect(result.upperBodyOnly, isTrue);
    expect(result.bodyAngle, isNull);
  });

  test('upper-body mode does not count a half rep', () {
    final sim = Sim(legsVisible: false);
    sim.counter.setMode(PushupMode.knees);
    sim.hold(sim._pose(elbowDeg: 170), 10);
    sim.ramp(from: 170, to: 125, frames: 12);
    sim.hold(sim._pose(elbowDeg: 125), 4);
    sim.ramp(from: 125, to: 170, frames: 12);
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 0);
    expect(result.upperBodyOnly, isTrue);
  });

  test('upper-body mode counts even when the wrist wobbles', () {
    final sim = Sim(legsVisible: false);
    sim.counter.setMode(PushupMode.knees);
    sim.hold(sim._pose(elbowDeg: 170), 10);
    sim.ramp(from: 170, to: 80, frames: 12);
    sim.hold(sim._pose(elbowDeg: 80), 4);
    sim.hold(sim._pose(elbowDeg: 80, wristShift: -0.30), 14);
    sim.ramp(from: 80, to: 170, frames: 12);
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 1);
    expect(sim.updates.any((u) => u.message.contains('hands still')), isFalse);
  });

  test('upper-body mode counts a front-view rep from the arm reach', () {
    final sim = Sim(legsVisible: false);
    sim.counter.setMode(PushupMode.knees);
    // The elbow angle stays at 165 degrees, as a front camera can show it.
    // Only the shoulder-to-hand reach gets shorter, then longer again.
    sim.hold(sim._pose(elbowDeg: 165, armScale: 1.0), 10);
    for (var i = 1; i <= 14; i++) {
      final k = 1.0 - 0.28 * (i / 14);
      sim.step(sim._pose(elbowDeg: 165, armScale: k));
    }
    sim.hold(sim._pose(elbowDeg: 165, armScale: 0.72), 6);
    for (var i = 1; i <= 14; i++) {
      final k = 0.72 + 0.28 * (i / 14);
      sim.step(sim._pose(elbowDeg: 165, armScale: k));
    }
    final result = sim.hold(sim._pose(elbowDeg: 165, armScale: 1.0), 8);
    expect(result.reps, 1);
    expect(result.upperBodyOnly, isTrue);
  });

  test('tucked elbows count and show a small flare angle', () {
    final sim = Sim(flareDeg: 45);
    final result = sim.doRep();
    expect(result.reps, 1);
    final flares = sim.updates
        .where((u) => u.elbowFlare != null)
        .map((u) => u.elbowFlare!);
    expect(flares.reduce(math.min), closeTo(45, 4));
  });

  test('flared elbows do not count and ask to tuck the elbows', () {
    final sim = Sim(flareDeg: 92);
    final result = sim.doRep();
    expect(result.reps, 0);
    expect(
      sim.updates.any((u) => u.message.contains('elbows closer to your body')),
      isTrue,
    );
    expect(sim.updates.any((u) => u.formOk == false), isTrue);
    // A clean rep with tucked elbows still counts after the bad one.
    sim.flareDeg = 45;
    expect(sim.doRep().reps, 1);
  });

  test('moderate elbow flare up to the limit still counts', () {
    final sim = Sim(flareDeg: 60);
    expect(sim.doRep().reps, 1);
  });

  test('elbow flare over the limit does not count', () {
    final sim = Sim(flareDeg: 85);
    expect(sim.doRep().reps, 0);
    expect(sim.updates.any((u) => u.formOk == false), isTrue);
  });

  test('a short flare spike does not spoil a good rep', () {
    final sim = Sim(flareDeg: 45);
    sim.hold(sim._pose(elbowDeg: 170), 10);
    // Two frames of noise that read wide, then a clean descent.
    sim.step(sim._pose(elbowDeg: 120));
    sim.flareDeg = 95;
    sim.step(sim._pose(elbowDeg: 115));
    sim.step(sim._pose(elbowDeg: 110));
    sim.flareDeg = 45;
    sim.ramp(from: 110, to: 80, frames: 6);
    sim.hold(sim._pose(elbowDeg: 80), 4);
    sim.ramp(from: 80, to: 170, frames: 12);
    expect(sim.hold(sim._pose(elbowDeg: 170), 8).reps, 1);
  });

  test('a flared far arm still blocks the rep', () {
    // The near arm is tucked, but the far arm swings out to the side.
    final sim = Sim(flareDeg: 45, otherFlareDeg: 92, bothArmsVisible: true);
    expect(sim.doRep().reps, 0);
    expect(
      sim.updates.any((u) => u.message.contains('elbows closer to your body')),
      isTrue,
    );
  });

  test('missing landmarks do not throw', () {
    final counter = PushupRepCounter();
    final result = counter.update(const [], timestampMs: 100);
    expect(result.visible, isFalse);
    expect(result.reps, 0);
  });

  test('wide frames are corrected for aspect ratio', () {
    const wide = 16 / 9;
    final sim = Sim(aspect: wide);
    sim.hold(sim._pose(elbowDeg: 170), 6);
    final top = sim.step();
    expect(top.visible, isTrue);
    expect(top.elbowAngle!, closeTo(170, 3));
    expect(top.bodyAngle!, greaterThan(165));

    final bentSim = Sim(aspect: wide);
    bentSim.hold(bentSim._pose(elbowDeg: 135), 6);
    final bent = bentSim.step();
    expect(bent.elbowAngle!, closeTo(135, 3));

    // The same pixels read with aspect 1 give a wrong elbow angle.
    final stretched = PushupRepCounter();
    final raw = pose(elbowDeg: 135, aspect: wide);
    final wrong = stretched.update(raw, timestampMs: 1000, aspectRatio: 1.0);
    expect((wrong.elbowAngle! - 135).abs(), greaterThan(5));
  });

  test('reset clears the count and the rep in progress', () {
    final sim = Sim();
    sim.doRep();
    expect(sim.counter.snapshot.reps, 1);
    sim.counter.reset();
    expect(sim.counter.snapshot.reps, 0);
    expect(sim.counter.snapshot.phase, CounterPhase.waiting);
    final fresh = sim.doRep();
    expect(fresh.reps, 1);
  });

  test('normal mode rejects knee push-ups', () {
    final sim = Sim(flareDeg: 45, kneeRatio: 0.05);
    final result = sim.doRep();
    expect(result.reps, 0);
    expect(sim.updates.any((u) => u.message.contains('knee push-up')), isTrue);
  });

  test('normal mode counts lifted knees', () {
    final sim = Sim(flareDeg: 45, kneeRatio: 0.95);
    expect(sim.doRep().reps, 1);
  });

  test('normal mode counts lifted knees when the image reads low', () {
    // A low side camera can put the knee at the same image height as the
    // hand, even when the knee is off the floor. The 3D points still show
    // the knee is lifted, so the rep must count.
    final sim = Sim(flareDeg: 45, kneeRatio: 0.95);
    sim.patch = (points) {
      final out = [...points];
      out[26] = PosePoint(x: out[26].x, y: out[16].y, visibility: 0.9);
      return out;
    };
    expect(sim.doRep().reps, 1);
  });

  test('normal mode rejects knee push-ups when the picked knee is hidden', () {
    final sim = Sim(flareDeg: 45, kneeRatio: 0.05);
    // A side view: the knee on the picked arm side hides behind the body. The
    // far knee is in view and rests on the floor next to the hands.
    sim.patch = (points) {
      final out = [...points];
      out[26] = PosePoint(x: out[26].x, y: out[26].y, visibility: 0.12);
      out[25] = const PosePoint(x: 0.31, y: 0.66, visibility: 0.9);
      out[11] = const PosePoint(x: 0.606, y: 0.48, visibility: 0.9);
      out[15] = const PosePoint(x: 0.62, y: 0.66, visibility: 0.9);
      return out;
    };
    final result = sim.doRep();
    expect(result.reps, 0);
    expect(result.kneeLift, isNotNull);
    expect(result.kneeLift!, lessThan(0.25));
    expect(sim.updates.any((u) => u.message.contains('knee push-up')), isTrue);
  });

  test('normal mode asks for the knees to be in view', () {
    final sim = Sim(flareDeg: 45, kneeRatio: 0.95);
    sim.patch = (points) {
      final out = [...points];
      out[26] = const PosePoint(x: 0.55, y: 1.2, visibility: 0.9);
      return out;
    };
    final result = sim.doRep();
    expect(result.reps, 0);
    expect(result.kneeLift, isNull);
    expect(sim.updates.any((u) => u.message.contains('knees are in view')), isTrue);
  });

  test('normal mode counts when the knees hide during the descent', () {
    final sim = Sim(flareDeg: 45, kneeRatio: 0.95);
    var hideKnees = false;
    sim.patch = (points) {
      if (!hideKnees) return points;
      final out = [...points];
      out[25] = const PosePoint(x: 0.5, y: 0.5, visibility: 0.0);
      out[26] = const PosePoint(x: 0.5, y: 0.5, visibility: 0.0);
      return out;
    };
    // Knees are visible and off the floor at the top of the plank.
    sim.hold(sim._pose(elbowDeg: 170), 10);
    // Going down, the upper body hides the knees from the camera.
    hideKnees = true;
    sim.ramp(from: 170, to: 80, frames: 12);
    sim.hold(sim._pose(elbowDeg: 80), 8);
    sim.ramp(from: 80, to: 170, frames: 12);
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 1);
    expect(
      sim.updates.any((u) => u.message.contains('knees are in view')),
      isFalse,
    );
  });

  test('a low confidence knee still counts as seen', () {
    final sim = Sim(flareDeg: 45, kneeRatio: 0.05);
    sim.patch = (points) {
      final out = [...points];
      out[26] = PosePoint(x: out[26].x, y: out[26].y, visibility: 0.2);
      return out;
    };
    final result = sim.doRep();
    expect(result.reps, 0);
    expect(result.kneeLift, isNotNull);
    expect(result.kneeLift!, lessThan(0.25));
  });

  test('knee mode counts knee push-ups', () {
    final sim = Sim(flareDeg: 45, kneeRatio: 0.05);
    sim.counter.setMode(PushupMode.knees);
    final result = sim.doRep();
    expect(result.reps, 1);
    expect(result.upperBodyOnly, isFalse);
  });

  test('knee mode rejects lifted knees', () {
    final sim = Sim(flareDeg: 45, kneeRatio: 0.95);
    sim.counter.setMode(PushupMode.knees);
    final result = sim.doRep();
    expect(result.reps, 0);
    expect(
      sim.updates.any((u) => u.message.contains('normal push-up')),
      isTrue,
    );
  });

  test('knee mode counts when knees are not in view', () {
    final sim = Sim(legsVisible: false);
    sim.counter.setMode(PushupMode.knees);
    expect(sim.doRep().reps, 1);
  });

  test('switching mode clears the count', () {
    final sim = Sim();
    sim.doRep();
    expect(sim.counter.snapshot.reps, 1);
    sim.counter.setMode(PushupMode.knees);
    expect(sim.counter.snapshot.reps, 0);
    expect(sim.counter.mode, PushupMode.knees);
  });

  test('arms out of view at the bottom show no warning and the rep counts', () {
    final sim = Sim();
    sim.hold(sim._pose(elbowDeg: 170), 10);
    sim.ramp(from: 170, to: 80, frames: 12);
    sim.hold(sim._pose(elbowDeg: 80), 3);
    // At the bottom the arms drop out of the frame for about one second.
    sim.patch = (points) {
      final out = [...points];
      for (final i in [11, 12, 13, 14, 15, 16]) {
        out[i] = const PosePoint(x: 0.5, y: 0.5, visibility: 0.0);
      }
      return out;
    };
    final before = sim.updates.length;
    sim.hold(sim._pose(elbowDeg: 80), 35);
    final during = sim.updates.sublist(before);
    expect(during.every((u) => u.visible), isFalse);
    expect(
      during.any(
        (u) =>
            u.message.contains('Stay in view') ||
            u.message.contains('in the frame'),
      ),
      isFalse,
    );
    expect(during.last.phase, CounterPhase.down);
    sim.patch = null;
    sim.ramp(from: 80, to: 170, frames: 12);
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 1);
  });

  test('normal mode rejects knee push-ups when the knee height reads high', () {
    // Knee push-ups can read above the floor line, because the knee joint is
    // higher than the wrist joint. The 3D shoulder-hip-knee angle is bent, so
    // the counter still sees the knees are on the floor.
    final sim = Sim(flareDeg: 45, kneeRatio: 0.3);
    final result = sim.doRep();
    expect(result.reps, 0);
    expect(sim.updates.any((u) => u.message.contains('knee push-up')), isTrue);
  });

  test('knees reading low mid-rep show no warning and the rep counts', () {
    final sim = Sim(flareDeg: 45, kneeRatio: 0.95);
    sim.hold(sim._pose(elbowDeg: 170), 10);
    // While lowering, the knee points move near the hands as the chest drops.
    sim.kneeRatio = 0.05;
    sim.ramp(from: 170, to: 80, frames: 12);
    sim.hold(sim._pose(elbowDeg: 80), 6);
    sim.ramp(from: 80, to: 170, frames: 12);
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 1);
    expect(
      sim.updates.any(
        (u) =>
            u.message.contains('knees are in view') ||
            u.message.contains('knee push-up'),
      ),
      isFalse,
    );
  });
}
