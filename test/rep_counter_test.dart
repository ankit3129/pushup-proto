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
  double visibility = 0.94,
  bool rightSide = true,
  double aspect = _aspect,
  bool legsVisible = true,
  double armScale = 1.0,
}) {
  final points = List.generate(
    33,
    (_) => const PosePoint(x: 0.5, y: 0.5, visibility: 0.05),
  );
  const upperArm = 0.08;
  final theta = elbowDeg * math.pi / 180;
  const elbowX = 0.62;
  const elbowY = 0.56;
  const wristY = 0.66;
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
  return points;
}

/// Builds 3D world body points. The torso runs from the shoulder to the hip
/// along x. The upper arm makes [flareDeg] degrees with the torso: about 45
/// for tucked elbows and about 90 for flared elbows.
List<PosePoint3D> worldPose({
  required double flareDeg,
  bool rightSide = true,
  double kneeRatio = 0.95,
}) {
  final points = List.generate(33, (_) => const PosePoint3D(x: 0, y: 0, z: 0));
  final f = flareDeg * math.pi / 180;
  const shoulder = PosePoint3D(x: 0, y: 0, z: 0);
  const hip = PosePoint3D(x: 0.4, y: 0, z: 0);
  final elbow = PosePoint3D(x: 0.3 * math.cos(f), y: 0, z: 0.3 * math.sin(f));
  const wrist = PosePoint3D(x: 0.3, y: 0.4, z: 0);
  const ankle = PosePoint3D(x: 0.8, y: 0, z: 0);
  final knee = PosePoint3D(x: -0.2, y: 0.4 - 0.5 * kneeRatio, z: 0);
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
  }) : counter = PushupRepCounter(config);

  final PushupRepCounter counter;
  final bool rightSide;
  final double aspect;
  final bool legsVisible;

  /// When set, every frame also gets 3D world body points with this upper-arm
  /// flare angle while the elbows are bent. At the top of a rep the upper arm
  /// is straight down, so the flare there is 90 degrees.
  double? flareDeg;

  /// When set, the world landmarks carry knees at this height ratio. Near 0
  /// means knees on the floor, near 1 means knees lifted.
  double? kneeRatio;
  final List<CounterUpdate> updates = [];
  double _t = 0;
  double _currentElbow = 170;
  List<PosePoint>? _last;

  CounterUpdate step([List<PosePoint>? next]) {
    _t += 33;
    if (next != null) _last = next;
    final flare = flareDeg;
    final kr = kneeRatio;
    final world = (flare == null && kr == null)
        ? null
        : worldPose(
            flareDeg: _currentElbow >= 150 ? 90 : (flare ?? 45),
            rightSide: rightSide,
            kneeRatio: kr ?? 0.95,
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
    double visibility = 0.94,
    double armScale = 1.0,
  }) {
    _currentElbow = elbowDeg;
    return pose(
      elbowDeg: elbowDeg,
      bodySag: bodySag,
      wristShift: wristShift,
      visibility: visibility,
      rightSide: rightSide,
      aspect: aspect,
      legsVisible: legsVisible,
      armScale: armScale,
    );
  }

  void ramp({
    required double from,
    required double to,
    required int frames,
    double bodySag = 0.0,
    double wristShift = 0.0,
  }) {
    for (var i = 1; i <= frames; i++) {
      final t = i / frames;
      step(
        _pose(
          elbowDeg: from + (to - from) * t,
          bodySag: bodySag,
          wristShift: wristShift,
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

  test(
    'does not count a rep when the hands move mid-rep, then counts a clean one',
    () {
      final sim = Sim();
      sim.hold(sim._pose(elbowDeg: 170), 10);
      sim.ramp(from: 170, to: 80, frames: 12, wristShift: 0.24);
      sim.hold(sim._pose(elbowDeg: 80, wristShift: 0.24), 8);
      sim.ramp(from: 80, to: 170, frames: 12, wristShift: 0.24);
      sim.hold(sim._pose(elbowDeg: 170, wristShift: 0.24), 6);
      expect(sim.counter.snapshot.reps, 0);
      expect(sim.updates.any((u) => u.message.contains('hands still')), isTrue);
      sim.hold(sim._pose(elbowDeg: 170), 8);
      final good = sim.doRep();
      expect(good.reps, 1);
    },
  );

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
    final lost = sim.loseBody(40);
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
      points[16] = const PosePoint(x: 1.05, y: 0.5, visibility: 0.95);
      final result = sim.hidePose(points);
      expect(result.visible, isFalse);
      expect(result.reps, 0);
    },
  );

  test('counts reps when the legs are out of view (upper-body mode)', () {
    final sim = Sim(legsVisible: false);
    final result = sim.doRep();
    expect(result.reps, 1);
    expect(result.visible, isTrue);
    expect(result.upperBodyOnly, isTrue);
    expect(result.bodyAngle, isNull);
  });

  test('upper-body mode does not count a half rep', () {
    final sim = Sim(legsVisible: false);
    sim.hold(sim._pose(elbowDeg: 170), 10);
    sim.ramp(from: 170, to: 125, frames: 12);
    sim.hold(sim._pose(elbowDeg: 125), 4);
    sim.ramp(from: 125, to: 170, frames: 12);
    final result = sim.hold(sim._pose(elbowDeg: 170), 8);
    expect(result.reps, 0);
    expect(result.upperBodyOnly, isTrue);
  });

  test('upper-body mode rejects moving hands', () {
    final sim = Sim(legsVisible: false);
    sim.hold(sim._pose(elbowDeg: 170), 10);
    sim.ramp(from: 170, to: 80, frames: 12, wristShift: 0.24);
    sim.hold(sim._pose(elbowDeg: 80, wristShift: 0.24), 8);
    sim.ramp(from: 80, to: 170, frames: 12, wristShift: 0.24);
    sim.hold(sim._pose(elbowDeg: 170, wristShift: 0.24), 6);
    expect(sim.counter.snapshot.reps, 0);
    expect(sim.updates.any((u) => u.message.contains('hands still')), isTrue);
  });

  test('upper-body mode counts a front-view rep from the arm reach', () {
    final sim = Sim(legsVisible: false);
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
    final bottom = sim.updates.lastWhere(
      (u) => u.phase == CounterPhase.down && u.elbowFlare != null,
    );
    expect(bottom.elbowFlare!, closeTo(45, 4));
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
}
