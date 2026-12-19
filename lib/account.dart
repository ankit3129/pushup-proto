import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'profile.dart';
import 'profile_setup_page.dart';

/// Accounts run in the phone app. The web prototype works without an account.
bool get accountEnabled => !kIsWeb;

/// Starts Firebase. Does nothing on the web build.
Future<void> initFirebase() async {
  if (!accountEnabled) return;
  await Firebase.initializeApp();
}

Future<void> signOut() async {
  if (!accountEnabled) return;
  await FirebaseAuth.instance.signOut();
}

String? get signedInEmail {
  if (!accountEnabled) return null;
  return FirebaseAuth.instance.currentUser?.email;
}

/// Loads the player document. A brand-new account gets a starter document so
/// Elo and record exist before the player fills in the profile questions.
Future<PlayerProfile> loadOrCreateProfile(String uid, String email) async {
  final ref = FirebaseFirestore.instance.collection('users').doc(uid);
  final snap = await ref.get();
  if (snap.exists) {
    return PlayerProfile.fromMap(uid, snap.data() ?? <String, dynamic>{});
  }
  final starter = <String, dynamic>{
    'email': email,
    'elo': 1000,
    'wins': 0,
    'losses': 0,
    'createdAt': FieldValue.serverTimestamp(),
  };
  await ref.set(starter);
  return PlayerProfile.fromMap(uid, starter);
}

/// Saves the profile answers and reserves the username in one Firestore
/// transaction. Usernames are unique regardless of letter case.
Future<PlayerProfile> savePlayerProfile({
  required String uid,
  required String email,
  required ProfileDraft draft,
}) async {
  final db = FirebaseFirestore.instance;
  final userRef = db.collection('users').doc(uid);
  final displayName = draft.username.trim();
  final lowerName = normalizeUsername(displayName);
  final nameRef = db.collection('usernames').doc(lowerName);

  try {
    return await db.runTransaction((transaction) async {
      // Read everything first. Firestore transactions require reads before
      // writes.
      final nameSnap = await transaction.get(nameRef);
      final userSnap = await transaction.get(userRef);
      final oldData = userSnap.data() ?? <String, dynamic>{};
      final oldLower = oldData['usernameLower'] is String
          ? oldData['usernameLower'] as String
          : '';

      DocumentReference<Map<String, dynamic>>? previousToDelete;
      if (oldLower.isNotEmpty && oldLower != lowerName) {
        final previousRef = db.collection('usernames').doc(oldLower);
        final previousSnap = await transaction.get(previousRef);
        if (previousSnap.exists && previousSnap.data()?['uid'] == uid) {
          previousToDelete = previousRef;
        }
      }

      if (nameSnap.exists && nameSnap.data()?['uid'] != uid) {
        throw const UsernameTakenException();
      }

      final elo = oldData['elo'] is num
          ? (oldData['elo'] as num).toInt()
          : 1000;
      final wins = oldData['wins'] is num
          ? (oldData['wins'] as num).toInt()
          : 0;
      final losses = oldData['losses'] is num
          ? (oldData['losses'] as num).toInt()
          : 0;

      if (previousToDelete != null) {
        transaction.delete(previousToDelete);
      }
      transaction.set(nameRef, {
        'uid': uid,
        'username': displayName,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(userRef, {
        'email': email,
        'username': displayName,
        'usernameLower': lowerName,
        'age': draft.age,
        'gender': draft.gender.key,
        'weightKg': draft.weightKg,
        'heightCm': draft.heightCm,
        'maxPushups': draft.maxPushups,
        'profileComplete': true,
        'elo': elo,
        'wins': wins,
        'losses': losses,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return PlayerProfile(
        uid: uid,
        email: email,
        username: displayName,
        age: draft.age,
        gender: draft.gender,
        weightKg: draft.weightKg,
        heightCm: draft.heightCm,
        maxPushups: draft.maxPushups,
        elo: elo,
        wins: wins,
        losses: losses,
      );
    });
  } on UsernameTakenException {
    rethrow;
  } on FirebaseException catch (error) {
    if (error.code == 'permission-denied') {
      throw const ProfileSaveException(
        'The server refused to save your profile. The app owner needs to set the Firestore rules.',
      );
    }
    if (error.code == 'unavailable' || error.code == 'network-request-failed') {
      throw const ProfileSaveException(
        'No internet. Check your connection and try again.',
      );
    }
    debugPrint('Profile save failed: ${error.code} ${error.message}');
    throw const ProfileSaveException('Could not save your profile. Try again.');
  } catch (error) {
    debugPrint('Profile save failed: $error');
    throw const ProfileSaveException('Could not save your profile. Try again.');
  }
}

/// Holds the signed-in player's profile so the counter screen can show it and
/// open the edit form.
class ProfileController extends ChangeNotifier {
  ProfileController({
    required this.uid,
    required this.email,
    required this.profile,
  });

  final String uid;
  final String email;
  PlayerProfile profile;

  Future<PlayerProfile> update(ProfileDraft draft) async {
    final saved = await savePlayerProfile(uid: uid, email: email, draft: draft);
    profile = saved;
    notifyListeners();
    return saved;
  }
}

/// Makes the current [ProfileController] available to the counter screen.
class ProfileScope extends InheritedNotifier<ProfileController> {
  const ProfileScope({
    super.key,
    required ProfileController controller,
    required super.child,
  }) : super(notifier: controller);

  static ProfileController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<ProfileScope>()?.notifier;
  }
}

/// Shows [child] only when a player is signed in and has finished their player
/// card. On the web, it shows the child directly.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.child});

  final Widget child;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Future<void> _init;

  @override
  void initState() {
    super.initState();
    _init = initFirebase();
  }

  @override
  Widget build(BuildContext context) {
    if (!accountEnabled) return widget.child;
    return FutureBuilder<void>(
      future: _init,
      builder: (context, initSnap) {
        if (initSnap.hasError) {
          return _CenteredNotice(
            message: 'Could not start the account service. Check your internet, then try again.',
            onRetry: () => setState(() => _init = initFirebase()),
          );
        }
        if (initSnap.connectionState != ConnectionState.done) {
          return const _CenteredNotice(loading: true);
        }
        return StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, authSnap) {
            if (authSnap.connectionState == ConnectionState.waiting) {
              return const _CenteredNotice(loading: true);
            }
            final user = authSnap.data;
            if (user == null) return const SignInPage();
            return _ProfileGate(
              key: ValueKey(user.uid),
              uid: user.uid,
              email: user.email ?? '',
              child: widget.child,
            );
          },
        );
      },
    );
  }
}

class _ProfileGate extends StatefulWidget {
  const _ProfileGate({
    super.key,
    required this.uid,
    required this.email,
    required this.child,
  });

  final String uid;
  final String email;
  final Widget child;

  @override
  State<_ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<_ProfileGate> {
  ProfileController? _controller;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final profile = await loadOrCreateProfile(widget.uid, widget.email);
      if (!mounted) return;
      setState(() {
        _controller = ProfileController(
          uid: widget.uid,
          email: widget.email,
          profile: profile,
        );
        _loading = false;
        _failed = false;
      });
    } catch (error) {
      debugPrint('Profile load failed: $error');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _failed = false;
    });
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _CenteredNotice(loading: true);
    final controller = _controller;
    if (_failed || controller == null) {
      return _CenteredNotice(
        message: 'Could not load your player card. Check your internet, then try again.',
        onRetry: _retry,
      );
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        if (!controller.profile.isComplete) {
          return ProfileSetupPage(
            editing: false,
            onSave: controller.update,
            onSignOut: () {
              unawaited(signOut());
            },
          );
        }
        return ProfileScope(controller: controller, child: widget.child);
      },
    );
  }
}

class _CenteredNotice extends StatelessWidget {
  const _CenteredNotice({this.loading = false, this.message, this.onRetry});

  final bool loading;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: chalkTheme(),
      child: Scaffold(
        backgroundColor: kChalk,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loading)
                  const CircularProgressIndicator(color: kCobalt)
                else ...[
                  const Icon(Icons.cloud_off_rounded, color: kAlert, size: 40),
                  const SizedBox(height: 14),
                  Text(
                    message ?? 'Something went wrong.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: kInk,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  if (onRetry != null) ...[
                    const SizedBox(height: 14),
                    OutlinedButton(
                      onPressed: onRetry,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kCobalt,
                        side: const BorderSide(color: kCobalt, width: 1.4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        textStyle: const TextStyle(
                          fontFamily: kBodyFont,
                          fontWeight: FontWeight.w700,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Try again'),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _authErrorText(FirebaseAuthException e) {
  switch (e.code) {
    case 'invalid-email':
      return 'Type a valid email address.';
    case 'user-disabled':
      return 'This account is turned off.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return 'Wrong email or password.';
    case 'email-already-in-use':
      return 'This email already has an account. Sign in instead.';
    case 'weak-password':
      return 'Use at least 6 characters for the password.';
    case 'network-request-failed':
      return 'No internet. Check your connection and try again.';
    case 'too-many-requests':
      return 'Too many tries. Wait a bit and try again.';
    default:
      return 'Sign-in failed (${e.code}).';
  }
}

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _createMode = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _email.text.trim();
    final password = _password.text;
    if (email.length < 3 || !email.contains('@') || !email.contains('.')) {
      setState(() => _error = 'Type a valid email address.');
      return;
    }
    if (password.length < 6) {
      setState(() => _error = 'Use at least 6 characters for the password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_createMode) {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
      // AuthGate listens for the sign-in and swaps the page.
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _authErrorText(e);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not reach the server. Check your internet.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _createMode ? 'Create account' : 'Sign in';
    return Theme(
      data: chalkTheme(),
      child: Scaffold(
        backgroundColor: kChalk,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        _BrandMark(),
                        SizedBox(width: 10),
                        Text(
                          'Push-up Counter',
                          style: TextStyle(
                            fontFamily: kDisplayFont,
                            fontWeight: FontWeight.w800,
                            fontSize: 25,
                            letterSpacing: 0.2,
                            color: kInk,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 34),
                    Text(
                      _createMode ? 'Create your account' : 'Sign in',
                      style: const TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w900,
                        fontSize: 56,
                        height: 0.92,
                        color: kInk,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _createMode
                          ? 'You start at 1000 Elo. Next, you will answer a few questions to build your player card.'
                          : 'Pick up your Elo, record, and player card where you left off.',
                      style: const TextStyle(
                        fontFamily: kBodyFont,
                        fontSize: 16,
                        height: 1.4,
                        color: kInkSoft,
                      ),
                    ),
                    const SizedBox(height: 26),
                    TextField(
                      controller: _email,
                      enabled: !_busy,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      style: const TextStyle(
                        fontFamily: kBodyFont,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: kInk,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.mail_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _password,
                      enabled: !_busy,
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      style: const TextStyle(
                        fontFamily: kBodyFont,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: kInk,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        helperText: _createMode
                            ? 'Use 6 or more characters.'
                            : null,
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Row(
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
                                color: kAlert,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 22),
                    FilledButton(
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
                          : Text(title),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _createMode = !_createMode;
                                _error = null;
                              }),
                        style: TextButton.styleFrom(
                          foregroundColor: kCobalt,
                          textStyle: const TextStyle(
                            fontFamily: kBodyFont,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: Text(
                          _createMode
                              ? 'I already have an account. Sign in.'
                              : 'New here? Create an account.',
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Your email is used only for your account and rank.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: kBodyFont,
                        fontSize: 12.5,
                        height: 1.35,
                        color: kInkSoft,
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
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: kCobalt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.fitness_center_rounded,
        color: Colors.white,
        size: 21,
      ),
    );
  }
}
