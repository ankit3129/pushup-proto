import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Accounts run in the phone app. The web prototype works without an account.
bool get accountEnabled => !kIsWeb;

const _background = Color(0xFF0B0F14);
const _surface = Color(0xFF141B24);
const _line = Color(0xFF263140);
const _accent = Color(0xFFC7F36B);
const _bad = Color(0xFFF27373);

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

/// Creates the player document on the first sign-in.
/// Existing players keep their Elo and record.
Future<void> ensureProfile(String uid, String email) async {
  try {
    final ref = FirebaseFirestore.instance.collection('users').doc(uid);
    final snap = await ref.get();
    if (snap.exists) return;
    await ref.set({
      'email': email,
      'elo': 1000,
      'wins': 0,
      'losses': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
  } catch (error) {
    debugPrint('Profile setup failed: $error');
  }
}

/// Shows [child] only when a player is signed in. On the web, it shows the
/// child directly.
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
            message:
                'Could not start the account service. Check your internet, then try again.',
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
  late final Future<void> _profile;

  @override
  void initState() {
    super.initState();
    _profile = ensureProfile(widget.uid, widget.email);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _profile,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const _CenteredNotice(loading: true);
        }
        return widget.child;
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
    return Scaffold(
      backgroundColor: _background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                const CircularProgressIndicator(color: _accent)
              else ...[
                const Icon(Icons.cloud_off_rounded, color: _bad, size: 40),
                const SizedBox(height: 14),
                Text(
                  message ?? 'Something went wrong.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
                if (onRetry != null) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
                ],
              ],
            ],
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
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: _accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _accent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Icon(
                            Icons.fitness_center,
                            color: _accent,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Push-up Counter',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Sign in to keep your rank and Elo.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _email,
                      enabled: !_busy,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      enabled: !_busy,
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Password (6 or more characters)',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: _bad,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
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
                      child: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(title),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _createMode = !_createMode;
                              _error = null;
                            }),
                      child: Text(
                        _createMode
                            ? 'I already have an account. Sign in.'
                            : 'New here? Create an account.',
                      ),
                    ),
                    const Text(
                      'Your email is used only for your account and rank.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11.5, color: Colors.white54),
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
