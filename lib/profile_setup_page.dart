import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'profile.dart';

/// Two-step form that builds or edits the player card after sign-in.
///
/// Step 1 claims a unique username. Step 2 asks for age, gender, weight,
/// height, and max push-ups. The card at the top updates as the player types.
class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({
    super.key,
    this.initial,
    this.editing = false,
    required this.onSave,
    this.onSignOut,
  });

  /// Existing profile when editing. Null for first-time setup.
  final PlayerProfile? initial;

  /// True when opened from the Account card.
  final bool editing;

  /// Saves the answers and returns the saved profile.
  final Future<PlayerProfile> Function(ProfileDraft draft) onSave;

  /// Shown during first-time setup so the player can switch accounts.
  final VoidCallback? onSignOut;

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final _nameFormKey = GlobalKey<FormState>();
  final _baselineFormKey = GlobalKey<FormState>();

  late final TextEditingController _username;
  late final TextEditingController _age;
  late final TextEditingController _weight;
  late final TextEditingController _height;
  late final TextEditingController _maxPushups;

  ProfileGender? _gender;
  late final int _elo;
  int _step = 0;
  bool _busy = false;
  String? _usernameError;
  String? _genderError;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _username = TextEditingController(text: initial?.username ?? '');
    _age = TextEditingController(text: _positiveIntText(initial?.age));
    _weight = TextEditingController(text: _measurementText(initial?.weightKg));
    _height = TextEditingController(text: _measurementText(initial?.heightCm));
    _maxPushups = TextEditingController(
      text: initial != null && initial.isComplete
          ? '${initial.maxPushups}'
          : '',
    );
    _gender = initial?.gender;
    _elo = initial?.elo ?? 1000;
    for (final controller in [_username, _age, _weight, _height, _maxPushups]) {
      controller.addListener(_onFieldChanged);
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _age.dispose();
    _weight.dispose();
    _height.dispose();
    _maxPushups.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    if (!mounted) return;
    setState(() {
      if (_usernameError != null) _usernameError = null;
    });
  }

  void _next() {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final valid = _nameFormKey.currentState?.validate() ?? false;
    if (!valid) return;
    setState(() {
      _usernameError = null;
      _error = null;
      _step = 1;
    });
  }

  void _back() {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _step = 0;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final baselineValid = _baselineFormKey.currentState?.validate() ?? false;
    final genderMissing = _gender == null;
    if (genderMissing || !baselineValid) {
      setState(() {
        if (genderMissing) _genderError = 'Pick one option.';
        _error = null;
      });
      return;
    }

    final draft = ProfileDraft(
      username: _username.text.trim(),
      age: int.parse(_age.text.trim()),
      gender: _gender!,
      weightKg: parseMeasurement(_weight.text)!,
      heightCm: parseMeasurement(_height.text)!,
      maxPushups: int.parse(_maxPushups.text.trim()),
    );

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await widget.onSave(draft);
      if (!mounted) return;
      if (widget.editing) {
        Navigator.of(context).pop(saved);
      } else {
        // The parent listens to the profile controller and swaps to the
        // counter as soon as the save finishes.
        setState(() => _busy = false);
      }
    } on UsernameTakenException {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _step = 0;
        _usernameError = 'That username is taken. Pick another.';
        _error = null;
      });
    } on ProfileSaveException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not save your profile. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final motion = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return Theme(
      data: chalkTheme(),
      child: Scaffold(
        backgroundColor: kChalk,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildTopBar(),
                    const SizedBox(height: 18),
                    _buildCard(),
                    const SizedBox(height: 26),
                    _buildStepBar(motion),
                    const SizedBox(height: 20),
                    AnimatedSwitcher(
                      duration: motion,
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (child, animation) =>
                          FadeTransition(opacity: animation, child: child),
                      child: _step == 0
                          ? KeyedSubtree(
                              key: const ValueKey('username-step'),
                              child: _buildUsernameStep(),
                            )
                          : KeyedSubtree(
                              key: const ValueKey('baseline-step'),
                              child: _buildBaselineStep(),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    if (widget.editing) {
      return Row(
        children: [
          IconButton(
            onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, color: kInk),
            tooltip: 'Back',
          ),
          const SizedBox(width: 2),
          const Expanded(
            child: Text(
              'Edit player card',
              style: TextStyle(
                fontFamily: kDisplayFont,
                fontWeight: FontWeight.w800,
                fontSize: 26,
                color: kInk,
              ),
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: kCobalt,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.fitness_center_rounded,
            color: Colors.white,
            size: 20,
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            'Push-up Counter',
            style: TextStyle(
              fontFamily: kDisplayFont,
              fontWeight: FontWeight.w800,
              fontSize: 25,
              color: kInk,
            ),
          ),
        ),
        if (widget.onSignOut != null)
          TextButton(
            onPressed: _busy ? null : widget.onSignOut,
            style: TextButton.styleFrom(
              foregroundColor: kInkSoft,
              textStyle: const TextStyle(
                fontFamily: kBodyFont,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Sign out'),
          ),
      ],
    );
  }

  Widget _buildCard() {
    final name = _username.text.trim();
    final maxPushups = _maxPushups.text.trim();
    final weight = parseMeasurement(_weight.text);
    final height = parseMeasurement(_height.text);
    final age = int.tryParse(_age.text.trim());

    return Container(
      margin: const EdgeInsets.only(right: 5, bottom: 5),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: kCobalt,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kInk, width: 2),
        boxShadow: const [BoxShadow(color: kInk, offset: Offset(5, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(
                'Player card',
                style: TextStyle(
                  fontFamily: kBodyFont,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xD9FFFFFF),
                ),
              ),
              const Spacer(),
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
                  'Elo $_elo',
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
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: Text(
                name.isEmpty ? 'Your name' : name,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: kDisplayFont,
                  fontWeight: FontWeight.w900,
                  fontSize: 46,
                  height: 0.92,
                  letterSpacing: 0.2,
                  color: name.isEmpty ? const Color(0x99FFFFFF) : Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: const Color(0x40FFFFFF)),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: _CardStat(
                  label: 'Max push-ups',
                  value: maxPushups.isEmpty ? '—' : maxPushups,
                  emphasize: true,
                ),
              ),
              Expanded(
                flex: 4,
                child: _CardStat(
                  label: 'Weight',
                  value: weight == null
                      ? '—'
                      : '${_formatMeasurement(weight)} kg',
                ),
              ),
              Expanded(
                flex: 4,
                child: _CardStat(
                  label: 'Height',
                  value: height == null
                      ? '—'
                      : '${_formatMeasurement(height)} cm',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _CardStat(
                  label: 'Age',
                  value: age == null ? '—' : '$age',
                ),
              ),
              Expanded(
                child: _CardStat(label: 'Gender', value: _gender?.label ?? '—'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepBar(Duration motion) {
    final onSecondStep = _step == 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step ${_step + 1} of 2',
          style: const TextStyle(
            fontFamily: kBodyFont,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: kInkSoft,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: kCobalt,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AnimatedContainer(
                duration: motion,
                height: 6,
                decoration: BoxDecoration(
                  color: onSecondStep ? kCobalt : kRule,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildUsernameStep() {
    return Form(
      key: _nameFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Claim your username',
            style: TextStyle(
              fontFamily: kDisplayFont,
              fontWeight: FontWeight.w900,
              fontSize: 40,
              height: 0.95,
              color: kInk,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Other players will see this name on the board. It has to be unique.',
            style: TextStyle(
              fontFamily: kBodyFont,
              fontSize: 15,
              height: 1.4,
              color: kInkSoft,
            ),
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _username,
            enabled: !_busy,
            maxLength: usernameMaxLength,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            onFieldSubmitted: (_) => _next(),
            validator: validateUsername,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_]')),
            ],
            style: const TextStyle(
              fontFamily: kBodyFont,
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: kInk,
            ),
            decoration: InputDecoration(
              labelText: 'Username',
              prefixIcon: const Icon(Icons.alternate_email_rounded),
              helperText:
                  '$usernameMinLength to $usernameMaxLength characters. Letters, numbers, and underscores.',
              helperMaxLines: 2,
              counterText: '',
              errorText: _usernameError,
              errorMaxLines: 2,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy ? null : _next,
              style: chalkPrimaryButtonStyle(),
              child: const Text('Next: set your baseline'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBaselineStep() {
    return Form(
      key: _baselineFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Set your baseline',
            style: TextStyle(
              fontFamily: kDisplayFont,
              fontWeight: FontWeight.w900,
              fontSize: 40,
              height: 0.95,
              color: kInk,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'These numbers go on your player card. You can change them any time.',
            style: TextStyle(
              fontFamily: kBodyFont,
              fontSize: 15,
              height: 1.4,
              color: kInkSoft,
            ),
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _age,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            validator: validateAge,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            style: _inputStyle,
            decoration: const InputDecoration(
              labelText: 'Age',
              suffixText: 'years',
              errorMaxLines: 2,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Gender',
            style: TextStyle(
              fontFamily: kBodyFont,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: kInk,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in ProfileGender.values)
                ChoiceChip(
                  label: Text(option.label),
                  selected: _gender == option,
                  onSelected: _busy
                      ? null
                      : (selected) {
                          if (!selected) return;
                          setState(() {
                            _gender = option;
                            _genderError = null;
                          });
                        },
                  showCheckmark: false,
                  selectedColor: kCobalt,
                  backgroundColor: const Color(0xB8FFFFFF),
                  side: BorderSide(
                    color: _gender == option ? kCobalt : kRule,
                    width: 1.2,
                  ),
                  labelStyle: TextStyle(
                    fontFamily: kBodyFont,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _gender == option ? Colors.white : kInk,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
            ],
          ),
          if (_genderError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _genderError!,
                style: const TextStyle(
                  fontFamily: kBodyFont,
                  color: kAlert,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: _weight,
                  enabled: !_busy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  validator: validateWeight,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    LengthLimitingTextInputFormatter(5),
                  ],
                  style: _inputStyle,
                  decoration: const InputDecoration(
                    labelText: 'Weight',
                    suffixText: 'kg',
                    errorMaxLines: 2,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _height,
                  enabled: !_busy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  validator: validateHeight,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    LengthLimitingTextInputFormatter(5),
                  ],
                  style: _inputStyle,
                  decoration: const InputDecoration(
                    labelText: 'Height',
                    suffixText: 'cm',
                    errorMaxLines: 2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _maxPushups,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            validator: validateMaxPushups,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            style: _inputStyle,
            decoration: const InputDecoration(
              labelText: 'Max push-ups',
              suffixText: 'reps',
              helperText: 'Your best single set with good form. A rough number is fine.',
              helperMaxLines: 2,
              errorMaxLines: 2,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: kAlert.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kAlert.withValues(alpha: 0.35)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.error_outline_rounded,
                      color: kAlert,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        fontFamily: kBodyFont,
                        color: kAlert,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              OutlinedButton(
                onPressed: _busy ? null : _back,
                style: OutlinedButton.styleFrom(
                  foregroundColor: kInk,
                  side: BorderSide(
                    color: kInk.withValues(alpha: 0.35),
                    width: 1.4,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  textStyle: const TextStyle(
                    fontFamily: kBodyFont,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Back'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  style: chalkPrimaryButtonStyle(),
                  child: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          widget.editing ? 'Save changes' : 'Create profile',
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static const TextStyle _inputStyle = TextStyle(
    fontFamily: kBodyFont,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: kInk,
  );
}

class _CardStat extends StatelessWidget {
  const _CardStat({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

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
            color: Color(0xB8FFFFFF),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontFamily: emphasize ? kDisplayFont : kBodyFont,
            fontWeight: emphasize ? FontWeight.w900 : FontWeight.w700,
            fontSize: emphasize ? 28 : 16,
            height: emphasize ? 1.0 : 1.15,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

String _positiveIntText(int? value) {
  if (value == null || value <= 0) return '';
  return '$value';
}

String _measurementText(double? value) {
  if (value == null || value <= 0) return '';
  return _formatMeasurement(value);
}

String _formatMeasurement(double value) {
  if (value == value.roundToDouble()) return value.round().toString();
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}
