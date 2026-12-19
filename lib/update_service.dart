import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'design.dart';
import 'update_check.dart';

/// Reads the latest published GitHub release. Returns null on network errors,
/// rate limits, or bad JSON so the app can stay quiet and keep working.
Future<AppRelease?> fetchLatestRelease({http.Client? client}) async {
  final ownClient = client == null;
  final httpClient = client ?? http.Client();
  try {
    final response = await httpClient
        .get(
          Uri.parse(latestReleaseApiUrl),
          headers: const {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'pushup-proto-app',
            'X-GitHub-Api-Version': '2022-11-28',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return null;
    return releaseFromJson(decoded);
  } catch (error) {
    debugPrint('Update check failed: $error');
    return null;
  } finally {
    if (ownClient) httpClient.close();
  }
}

/// Checks for a newer GitHub release when the phone app starts and whenever it
/// comes back to the foreground. The web build skips this check.
class UpdatePromptHost extends StatefulWidget {
  const UpdatePromptHost({super.key, required this.child});

  final Widget child;

  @override
  State<UpdatePromptHost> createState() => _UpdatePromptHostState();
}

class _UpdatePromptHostState extends State<UpdatePromptHost>
    with WidgetsBindingObserver {
  bool _checking = false;
  bool _dialogVisible = false;
  String? _promptedTag;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_checkForUpdates());
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !kIsWeb) {
      unawaited(_checkForUpdates());
    }
  }

  Future<void> _checkForUpdates({bool manual = false}) async {
    if (kIsWeb || _checking) return;
    if (!manual && _dialogVisible) return;
    _checking = true;
    try {
      final PackageInfo info;
      try {
        info = await PackageInfo.fromPlatform();
      } catch (_) {
        if (manual) _showSnack('Could not read the app version. Try again.');
        return;
      }
      final release = await fetchLatestRelease();
      if (!mounted) return;
      if (release == null) {
        if (manual) {
          _showSnack(
            'Could not check for updates. Check your internet and try again.',
          );
        }
        return;
      }
      if (!isNewerVersion(release.tagName, info.version)) {
        if (manual) {
          _showSnack('You have the latest version (${info.version}).');
        }
        return;
      }
      if (!manual && _promptedTag == release.tagName) return;

      _promptedTag = release.tagName;
      _dialogVisible = true;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) =>
            UpdateDialog(release: release, currentVersion: info.version),
      );
    } finally {
      _checking = false;
      _dialogVisible = false;
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return UpdatePromptScope(
      checkForUpdates: _checkForUpdates,
      child: widget.child,
    );
  }
}

/// Lets the Account card start a manual update check.
class UpdatePromptScope extends InheritedWidget {
  const UpdatePromptScope({
    super.key,
    required this.checkForUpdates,
    required super.child,
  });

  final Future<void> Function({bool manual}) checkForUpdates;

  static UpdatePromptScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<UpdatePromptScope>();
  }

  @override
  bool updateShouldNotify(UpdatePromptScope oldWidget) => false;
}

/// Shows the release version, download size, and release notes. "Download
/// update" opens the APK link in the phone browser; "Not now" closes the dialog.
class UpdateDialog extends StatefulWidget {
  const UpdateDialog({
    super.key,
    required this.release,
    required this.currentVersion,
  });

  final AppRelease release;
  final String currentVersion;

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  bool _opening = false;
  String? _error;

  Future<void> _openDownload() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _error = null;
    });

    final release = widget.release;
    var opened = false;
    try {
      opened = await _launch(release.downloadUrl);
      if (!opened && release.releaseUrl != release.downloadUrl) {
        opened = await _launch(release.releaseUrl);
      }
    } catch (_) {
      opened = false;
    }

    if (!mounted) return;
    if (opened) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _opening = false;
        _error = 'Could not open the download link. Check your internet and try again.';
      });
    }
  }

  Future<bool> _launch(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final release = widget.release;
    final notes = cleanReleaseNotes(release.notes);
    final size = release.apkSizeBytes == null
        ? ''
        : formatFileSize(release.apkSizeBytes!);
    final sizeText = size.isEmpty ? '' : ' ($size)';
    final message = release.hasApk
        ? 'You have ${widget.currentVersion}. Download the new APK$sizeText, then open it to install the update. Your account and Elo stay the same.'
        : 'You have ${widget.currentVersion}. Open the release page to download the new version. Your account and Elo stay the same.';

    return Theme(
      data: chalkTheme(),
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            decoration: BoxDecoration(
              color: kChalk,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: kInk, width: 2),
              boxShadow: const [BoxShadow(color: kInk, offset: Offset(5, 5))],
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: kCobalt,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.system_update_alt_rounded,
                          color: Colors.white,
                          size: 23,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: _opening
                            ? null
                            : () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded, color: kInkSoft),
                        tooltip: 'Close',
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Version ${release.version} is ready',
                    style: const TextStyle(
                      fontFamily: kDisplayFont,
                      fontWeight: FontWeight.w900,
                      fontSize: 38,
                      height: 0.95,
                      color: kInk,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    style: const TextStyle(
                      fontFamily: kBodyFont,
                      fontSize: 15,
                      height: 1.4,
                      color: kInkSoft,
                    ),
                  ),
                  if (notes.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxHeight: 140),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xB8FFFFFF),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: kRule),
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          notes,
                          style: const TextStyle(
                            fontFamily: kBodyFont,
                            fontSize: 13,
                            height: 1.4,
                            color: kInk,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(
                        fontFamily: kBodyFont,
                        color: kAlert,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _opening ? null : _openDownload,
                    style: chalkPrimaryButtonStyle(),
                    icon: _opening
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.download_rounded),
                    label: Text(
                      _opening
                          ? 'Opening download…'
                          : release.hasApk
                          ? 'Download update'
                          : 'Open release page',
                    ),
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton(
                      onPressed: _opening
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: kInkSoft,
                        textStyle: const TextStyle(
                          fontFamily: kBodyFont,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('Not now'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
