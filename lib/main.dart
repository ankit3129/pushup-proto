import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'account.dart';
import 'camera_preview.dart';
import 'design.dart';
import 'live_pose.dart';
import 'profile.dart';
import 'profile_setup_page.dart';
import 'rep_counter.dart';
import 'update_service.dart';

void main() {
  runApp(const PushupCounterApp());
}

const _background = Color(0xFF0B0F14);
const _surface = Color(0xFF141B24);
const _line = Color(0xFF263140);
const _accent = Color(0xFFC7F36B);
const _good = Color(0xFF5AD98E);
const _warn = Color(0xFFF5B955);
const _bad = Color(0xFFF27373);
const _info = Color(0xFF78B9F5);

Color _toneColor(CounterTone tone) => switch (tone) {
  CounterTone.good => _good,
  CounterTone.info => _info,
  CounterTone.warn => _warn,
  CounterTone.bad => _bad,
  CounterTone.neutral => Colors.white70,
};

class PushupCounterApp extends StatelessWidget {
  const PushupCounterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Push-up Counter',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _accent,
          brightness: Brightness.dark,
        ),
        fontFamily: kBodyFont,
      ),
      home: const UpdatePromptHost(child: AuthGate(child: CounterPage())),
    );
  }
}

class CounterPage extends StatefulWidget {
  const CounterPage({super.key});

  @override
  State<CounterPage> createState() => _CounterPageState();
}

class _CounterPageState extends State<CounterPage> {
  late final LivePoseController _controller;

  @override
  void initState() {
    super.initState();
    _controller = LivePoseController();
    unawaited(_controller.init());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final wide = MediaQuery.sizeOf(context).width >= 980;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1160),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(controller: _controller),
                      if (_controller.error != null) ...[
                        const SizedBox(height: 14),
                        _ErrorBanner(
                          message: _controller.error!,
                          showRetry:
                              !_controller.modelReady &&
                              !_controller.modelLoading &&
                              !_controller.cameraRunning,
                          onRetry: _controller.init,
                        ),
                      ],
                      const SizedBox(height: 16),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 5,
                              child: _Stage(controller: _controller),
                            ),
                            const SizedBox(width: 20),
                            SizedBox(
                              width: 340,
                              child: _SidePanel(controller: _controller),
                            ),
                          ],
                        )
                      else ...[
                        _Stage(controller: _controller),
                        const SizedBox(height: 16),
                        _SidePanel(controller: _controller),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.controller});

  final LivePoseController controller;

  @override
  Widget build(BuildContext context) {
    final String status;
    final Color dot;
    if (controller.modelLoading) {
      status = 'Loading pose model…';
      dot = _info;
    } else if (controller.modelReady) {
      status = controller.usingGpu ? 'Model ready · GPU' : 'Model ready · CPU';
      dot = _good;
    } else if (controller.error != null) {
      status = 'Model not loaded';
      dot = _bad;
    } else {
      status = 'Model not loaded';
      dot = Colors.white54;
    }
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: _accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _accent.withValues(alpha: 0.35)),
          ),
          child: const Icon(Icons.fitness_center, color: _accent, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Push-up Counter',
                style: TextStyle(
                  fontFamily: kDisplayFont,
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'On-device pose detection prototype',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: _line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(
                status,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({
    required this.message,
    required this.showRetry,
    required this.onRetry,
  });

  final String message;
  final bool showRetry;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bad.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _bad.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: _bad, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    height: 1.35,
                    fontSize: 13.5,
                  ),
                ),
                if (showRetry)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: OutlinedButton(
                      onPressed: onRetry,
                      child: const Text('Reload model'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stage extends StatelessWidget {
  const _Stage({required this.controller});

  final LivePoseController controller;

  @override
  Widget build(BuildContext context) {
    final running = controller.cameraRunning;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (running) ...[
            ColoredBox(
              color: Colors.black,
              child: Stack(
                children: [
                  CameraPreviewView(controller: controller),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: _LiveHud(
                      snapshot: controller.snapshot,
                      mode: controller.counter.mode,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: _MessageBanner(snapshot: controller.snapshot),
            ),
          ] else
            _SetupPanel(controller: controller),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  running
                      ? Icons.videocam_rounded
                      : Icons.videocam_off_outlined,
                  size: 18,
                  color: Colors.white.withValues(alpha: 0.55),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    running
                        ? '${controller.cameraLabel ?? 'Camera'} · video stays on this device'
                        : 'Camera is off',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                if (running) ...[
                  TextButton.icon(
                    onPressed: controller.resetCount,
                    icon: const Icon(Icons.restart_alt, size: 18),
                    label: const Text('Reset'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton.icon(
                    onPressed: controller.stopCamera,
                    icon: const Icon(Icons.stop_circle_outlined, size: 18),
                    label: const Text('Stop'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SetupPanel extends StatelessWidget {
  const _SetupPanel({required this.controller});

  final LivePoseController controller;

  @override
  Widget build(BuildContext context) {
    final loading = controller.modelLoading;
    final canStart = controller.modelReady && !controller.cameraStarting;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.videocam_outlined, color: _accent, size: 22),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Set up your camera',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _background.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _line),
            ),
            child: const Column(
              children: [
                _Tip(
                  number: '1',
                  text: 'Put the phone on the floor, to your side or at a diagonal. Use 1.2 to 1.8 m (4 to 6 ft) of space.',
                ),
                SizedBox(height: 12),
                _Tip(
                  number: '2',
                  text: 'Show your whole body if you can. Keep your knees in the frame so the app can tell knee push-ups from normal push-ups. If your legs do not fit, keep your shoulders, arms and hands in view. The app then uses upper-body mode.',
                ),
                SizedBox(height: 12),
                _Tip(
                  number: '3',
                  text: 'Use even light. Wear clothes that stand out from the floor.',
                ),
                SizedBox(height: 12),
                _Tip(
                  number: '4',
                  text: 'Get into a plank with straight arms. Lower your chest until your elbows bend to about 90 degrees. Push back up.',
                ),
              ],
            ),
          ),
          if (controller.cameras.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Camera',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: _background.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _line),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: controller.selectedCameraId,
                  isExpanded: true,
                  dropdownColor: _surface,
                  hint: const Text('Default camera'),
                  items: [
                    for (final camera in controller.cameras)
                      DropdownMenuItem(
                        value: camera.id,
                        child: Text(
                          camera.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: canStart ? controller.selectCamera : null,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: canStart ? controller.startCamera : null,
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: _background,
                disabledBackgroundColor: _line,
                disabledForegroundColor: Colors.white54,
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: controller.cameraStarting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.videocam_rounded),
              label: Text(
                controller.cameraStarting
                    ? 'Starting camera…'
                    : loading
                    ? 'Loading pose model…'
                    : 'Start camera',
              ),
            ),
          ),
          if (!controller.modelReady &&
              !loading &&
              !controller.cameraStarting) ...[
            const SizedBox(height: 8),
            Text(
              'The pose model must load before the camera can start.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.55),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: _accent,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: Colors.white.withValues(alpha: 0.82),
            ),
          ),
        ),
      ],
    );
  }
}

class _LiveHud extends StatelessWidget {
  const _LiveHud({required this.snapshot, required this.mode});

  final CounterUpdate snapshot;
  final PushupMode mode;

  @override
  Widget build(BuildContext context) {
    final visible = snapshot.visible;
    final color = visible ? _toneColor(snapshot.tone) : Colors.white54;
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.58),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${snapshot.reps}',
              style: TextStyle(
                fontFamily: kDisplayFont,
                fontSize: 46,
                height: 0.95,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                color: visible ? _accent : Colors.white,
              ),
            ),
            const SizedBox(width: 11),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'REPS',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _phaseLabel(snapshot, true, mode),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({required this.snapshot});

  final CounterUpdate snapshot;

  @override
  Widget build(BuildContext context) {
    final color = _toneColor(snapshot.tone);
    final icon = switch (snapshot.tone) {
      CounterTone.good => Icons.check_circle_rounded,
      CounterTone.warn => Icons.warning_amber_rounded,
      CounterTone.bad => Icons.error_rounded,
      CounterTone.info => Icons.info_outline_rounded,
      CounterTone.neutral => Icons.info_outline_rounded,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              snapshot.message,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidePanel extends StatelessWidget {
  const _SidePanel({required this.controller});

  final LivePoseController controller;

  @override
  Widget build(BuildContext context) {
    final config = controller.counter.config;
    final mode = controller.counter.mode;
    final kneeMode = mode == PushupMode.knees;
    final s = controller.snapshot;
    final running = controller.cameraRunning;
    final visible = running && s.visible;
    final tone = visible ? _toneColor(s.tone) : Colors.white54;
    final upperOnly = visible && s.upperBodyOnly;
    final bodyBad =
        visible &&
        !upperOnly &&
        !kneeMode &&
        s.bodyAngle != null &&
        s.bodyAngle! < config.straightAngle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PUSH-UP TYPE',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ModeButton(
                      label: 'Normal push-ups',
                      selected: mode == PushupMode.normal,
                      onTap: () => controller.setMode(PushupMode.normal),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ModeButton(
                      label: 'Knee push-ups',
                      selected: kneeMode,
                      onTap: () => controller.setMode(PushupMode.knees),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'REPS',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${s.reps}',
                    style: TextStyle(
                      fontFamily: kDisplayFont,
                      fontSize: 96,
                      height: 0.95,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                      color: visible ? _accent : Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _phaseLabel(s, running, mode),
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: tone,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Card(
          child: Column(
            children: [
              _AngleRow(
                label: 'Elbow angle',
                value: visible ? s.elbowAngle : null,
                hint:
                    'Top above ${config.upAngle.round()}° · bottom below ${config.downAngle.round()}°',
                color: visible && !s.formOk ? _warn : _accent,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: _line),
              ),
              _AngleRow(
                label: 'Elbow flare',
                value: visible ? s.elbowFlare : null,
                hint:
                    'Shown while you lower. Tuck elbows near 45° · above ${config.maxElbowFlare.round()}° will not count',
                color: visible && !s.formOk ? _warn : _accent,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: _line),
              ),
              _AngleRow(
                label: kneeMode
                    ? 'Knee push-ups'
                    : (upperOnly ? 'Upper-body mode' : 'Body line'),
                value: visible && !upperOnly && !kneeMode ? s.bodyAngle : null,
                hint: kneeMode
                    ? 'Knees stay on the floor. Body-line check is off. Reps count from elbow bend and arm reach.'
                    : upperOnly
                    ? 'Legs are not in view. Reps count from elbow bend and arm reach.'
                    : 'Keep above ${config.straightAngle.round()}° for a straight body',
                color: kneeMode || upperOnly ? _warn : (bodyBad ? _bad : _good),
              ),
              if (!kneeMode) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: _line),
                ),
                _KneeRow(
                  visible: visible,
                  lift: visible ? s.kneeLift : null,
                  floorShare: config.kneeOnFloorRatio,
                ),
              ],
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: _line),
              ),
              Row(
                children: [
                  Icon(
                    !visible
                        ? Icons.remove_circle_outline
                        : (s.formOk
                              ? Icons.check_circle_rounded
                              : Icons.cancel_rounded),
                    size: 18,
                    color: !visible
                        ? Colors.white38
                        : (s.formOk ? _good : _bad),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      !visible
                          ? 'Rep form: waiting for body'
                          : (s.formOk
                                ? 'Rep form: good'
                                : 'Rep form: will not count'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.lightbulb_outline_rounded,
                    size: 17,
                    color: _accent,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'How it counts',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'A rep counts when your elbows bend below ${config.downAngle.round()}° and straighten above ${config.upAngle.round()}°. The elbow angle uses the 3D body points when the model provides them, so the camera angle matters less. Keep your elbows tucked to your body. When you lower, the angle between your upper arm and your torso must stay under ${config.maxElbowFlare.round()}°. In Normal push-ups your knees must be in view at the top, off the floor, and in line with your hips and shoulders. If they hide while you lower, the rep still counts. In Knee push-ups your knees must stay on the floor and the body-line check is off. If your legs are out of view in Knee push-ups, upper-body mode turns on: it also checks how far your shoulders drop toward your hands and skips the body-line check. Move back to show your whole body for the strictest count. While you lower, the app does not warn you if your arms or knees leave the view. It waits for you to come back up. If the camera loses you for more than ${(config.dropoutCancelMs / 1000).toStringAsFixed(1)} s, the rep in progress is cancelled.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: Colors.white.withValues(alpha: 0.62),
                ),
              ),
            ],
          ),
        ),
        if (accountEnabled) ...[
          const SizedBox(height: 14),
          const _AccountCard(),
        ],
      ],
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard();

  Future<void> _editProfile(
    BuildContext context,
    ProfileController controller,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute<PlayerProfile>(
        builder: (_) => ProfileSetupPage(
          initial: controller.profile,
          editing: true,
          onSave: controller.update,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = ProfileScope.maybeOf(context);
    final profile = controller?.profile;
    final email = profile?.email ?? signedInEmail ?? 'Signed in';
    final complete = profile != null && profile.isComplete;
    final updater = UpdatePromptScope.maybeOf(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      decoration: BoxDecoration(
        color: kCobalt,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kInk, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            offset: Offset(0, 4),
            blurRadius: 12,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Player card',
                      style: TextStyle(
                        fontFamily: kBodyFont,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      complete ? profile.username : email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: complete
                          ? const TextStyle(
                              fontFamily: kDisplayFont,
                              fontSize: 34,
                              height: 0.95,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            )
                          : const TextStyle(
                              fontFamily: kBodyFont,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: kGold,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Elo ${profile?.elo ?? 1000}',
                  style: const TextStyle(
                    fontFamily: kBodyFont,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: kInk,
                  ),
                ),
              ),
            ],
          ),
          if (complete) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _PlayerStat(
                  label: 'Max push-ups',
                  value: '${profile.maxPushups}',
                ),
                _PlayerStat(
                  label: 'Weight',
                  value: '${_formatNumber(profile.weightKg)} kg',
                ),
                _PlayerStat(
                  label: 'Height',
                  value: '${_formatNumber(profile.heightCm)} cm',
                ),
                _PlayerStat(label: 'Age', value: '${profile.age}'),
                _PlayerStat(
                  label: 'Record',
                  value: '${profile.wins} wins, ${profile.losses} losses',
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Divider(color: Colors.white.withValues(alpha: 0.22), height: 1),
          const SizedBox(height: 4),
          Wrap(
            spacing: 2,
            runSpacing: 0,
            children: [
              if (controller != null)
                TextButton.icon(
                  onPressed: () => _editProfile(context, controller),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                      fontFamily: kBodyFont,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit profile'),
                ),
              if (updater != null)
                TextButton(
                  onPressed: () =>
                      unawaited(updater.checkForUpdates(manual: true)),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white70,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                      fontFamily: kBodyFont,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Check for updates'),
                ),
              TextButton(
                onPressed: signOut,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white70,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontFamily: kBodyFont,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlayerStat extends StatelessWidget {
  const _PlayerStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: kBodyFont,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          style: const TextStyle(
            fontFamily: kBodyFont,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

String _formatNumber(double value) {
  if (value == value.roundToDouble()) return value.round().toString();
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

String _phaseLabel(CounterUpdate s, bool running, PushupMode mode) {
  if (!running) return 'Camera off';
  if (!s.visible) {
    return s.phase == CounterPhase.waiting
        ? 'Body not in view'
        : 'Hold on · finish your rep';
  }
  final kneeMode = mode == PushupMode.knees;
  if (kneeMode) {
    return switch (s.phase) {
      CounterPhase.waiting => 'Knee · get in plank',
      CounterPhase.up => 'Knee · ready',
      CounterPhase.down => 'Knee · push up',
    };
  }
  if (s.upperBodyOnly) {
    return switch (s.phase) {
      CounterPhase.waiting => 'Upper-body · get in plank',
      CounterPhase.up => 'Upper-body · ready',
      CounterPhase.down => 'Upper-body · push up',
    };
  }
  return switch (s.phase) {
    CounterPhase.waiting => 'Waiting for plank',
    CounterPhase.up => 'Up · ready',
    CounterPhase.down => 'Down · push up',
  };
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      ),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    if (selected) {
      return FilledButton(
        onPressed: onTap,
        style: style.copyWith(
          backgroundColor: const WidgetStatePropertyAll(_accent),
          foregroundColor: const WidgetStatePropertyAll(_background),
        ),
        child: Text(label),
      );
    }
    return OutlinedButton(
      onPressed: onTap,
      style: style.copyWith(
        foregroundColor: const WidgetStatePropertyAll(Colors.white70),
        side: const WidgetStatePropertyAll(BorderSide(color: _line)),
      ),
      child: Text(label),
    );
  }
}

class _KneeRow extends StatelessWidget {
  const _KneeRow({
    required this.visible,
    required this.lift,
    required this.floorShare,
  });

  final bool visible;

  /// Knee height above the hand, as a share of the arm reach. Null when the
  /// camera does not see a knee.
  final double? lift;

  /// At or below this share the knees count as on the floor.
  final double floorShare;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final Color color;
    final String text;
    final double? height = lift;
    if (!visible) {
      icon = Icons.remove_circle_outline;
      color = Colors.white38;
      text = 'Knees: waiting for body';
    } else if (height == null) {
      icon = Icons.help_outline_rounded;
      color = _warn;
      text = 'Knees: not in view. Move back so the app can check them.';
    } else if (height <= floorShare) {
      icon = Icons.cancel_rounded;
      color = _bad;
      text =
          'Knees: on the floor (${(height * 100).round()}%). This rep will not count.';
    } else {
      icon = Icons.check_circle_rounded;
      color = _good;
      text = 'Knees: off the floor (${(height * 100).round()}%). Good.';
    }
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.78),
            ),
          ),
        ),
      ],
    );
  }
}

class _AngleRow extends StatelessWidget {
  const _AngleRow({
    required this.label,
    required this.value,
    required this.hint,
    required this.color,
  });

  final String label;
  final double? value;
  final String hint;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                hint,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.3,
                  color: Colors.white.withValues(alpha: 0.46),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value == null ? '—' : '${value!.round()}°',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
      ),
      child: child,
    );
  }
}
