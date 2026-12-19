/// Pure helpers for the GitHub release update check.
library;

const String githubRepo = 'ankit3129/pushup-proto';
const String latestReleaseApiUrl =
    'https://api.github.com/repos/$githubRepo/releases/latest';
const String apkAssetName = 'pushup-counter-prototype.apk';

/// The newest release published on GitHub.
class AppRelease {
  const AppRelease({
    required this.tagName,
    required this.version,
    required this.releaseUrl,
    required this.notes,
    this.apkUrl,
    this.apkSizeBytes,
  });

  /// Release tag, for example `v0.5.1`.
  final String tagName;

  /// Version without the leading `v`, for example `0.5.1`.
  final String version;

  /// GitHub release page, used as a fallback link.
  final String releaseUrl;

  /// Release notes written by the workflow.
  final String notes;

  /// Direct APK download link when the release has an APK asset.
  final String? apkUrl;
  final int? apkSizeBytes;

  bool get hasApk => apkUrl != null;

  /// Direct APK link if present, otherwise the release page.
  String get downloadUrl => apkUrl ?? releaseUrl;
}

/// Removes a leading `v` and build or pre-release suffixes.
String normalizeVersionTag(String raw) {
  var value = raw.trim();
  if (value.startsWith('v') || value.startsWith('V')) {
    value = value.substring(1);
  }
  final cut = value.indexOf(RegExp(r'[+-]'));
  if (cut >= 0) value = value.substring(0, cut);
  return value;
}

/// Turns `v0.5.1` or `0.5.1+6` into `[0, 5, 1]`. Returns null for bad tags.
List<int>? parseVersion(String raw) {
  final value = normalizeVersionTag(raw);
  if (value.isEmpty) return null;
  final parts = value.split('.');
  if (parts.length < 2 || parts.length > 4) return null;
  final numbers = <int>[];
  for (final part in parts) {
    if (part.isEmpty || !RegExp(r'^\d+$').hasMatch(part)) return null;
    numbers.add(int.parse(part));
  }
  return numbers;
}

/// Compares two version strings numerically. Missing parts count as zero, so
/// `0.5` equals `0.5.0`.
int compareVersions(String a, String b) {
  final left = parseVersion(a);
  final right = parseVersion(b);
  if (left == null && right == null) return 0;
  if (left == null) return -1;
  if (right == null) return 1;
  final length = left.length > right.length ? left.length : right.length;
  for (var i = 0; i < length; i++) {
    final l = i < left.length ? left[i] : 0;
    final r = i < right.length ? right[i] : 0;
    if (l != r) return l > r ? 1 : -1;
  }
  return 0;
}

/// True only when [latestTag] is a valid version newer than [currentVersion].
bool isNewerVersion(String latestTag, String currentVersion) {
  if (parseVersion(latestTag) == null || parseVersion(currentVersion) == null) {
    return false;
  }
  return compareVersions(latestTag, currentVersion) > 0;
}

/// Reads the GitHub "latest release" JSON. Returns null for a malformed reply
/// or a tag that is not a version number.
AppRelease? releaseFromJson(Map<String, dynamic> json) {
  final tag = json['tag_name'];
  final htmlUrl = json['html_url'];
  if (tag is! String || tag.trim().isEmpty) return null;
  if (htmlUrl is! String || !htmlUrl.startsWith('http')) return null;
  final version = normalizeVersionTag(tag);
  if (parseVersion(version) == null) return null;

  String? apkUrl;
  int? apkSize;
  Map<String, dynamic>? apkFallback;

  final assets = json['assets'];
  if (assets is List) {
    for (final raw in assets) {
      if (raw is! Map) continue;
      final asset = Map<String, dynamic>.from(raw);
      final name = asset['name'];
      final url = asset['browser_download_url'];
      if (name is! String || url is! String || !url.startsWith('http')) {
        continue;
      }
      final lowerName = name.toLowerCase();
      if (lowerName == apkAssetName.toLowerCase()) {
        apkUrl = url;
        apkSize = _intOrNull(asset['size']);
        break;
      }
      if (apkFallback == null && lowerName.endsWith('.apk')) {
        apkFallback = asset;
      }
    }
  }
  if (apkUrl == null && apkFallback != null) {
    apkUrl = apkFallback['browser_download_url'] as String;
    apkSize = _intOrNull(apkFallback['size']);
  }

  final body = json['body'];
  return AppRelease(
    tagName: tag.trim(),
    version: version,
    releaseUrl: htmlUrl,
    notes: body is String ? body.trim() : '',
    apkUrl: apkUrl,
    apkSizeBytes: apkSize,
  );
}

int? _intOrNull(Object? value) => value is num ? value.toInt() : null;

/// Human-readable download size for the update dialog.
String formatFileSize(int bytes) {
  if (bytes <= 0) return '';
  const mb = 1024 * 1024;
  if (bytes >= mb) {
    final value = bytes / mb;
    return '${value >= 10 ? value.round() : value.toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024).round()} KB';
}

/// Makes the workflow's Markdown release notes read cleanly in the dialog.
String cleanReleaseNotes(String raw, {int maxChars = 420}) {
  var text = raw.replaceAll('\r\n', '\n').trim();
  if (text.isEmpty) return '';
  text = text.replaceAll(RegExp(r'[*_`#]'), '');
  text = text.replaceAll(RegExp(r'^[ \t]*[-•][ \t]*', multiLine: true), '• ');
  text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  if (text.length > maxChars) {
    text = '${text.substring(0, maxChars).trimRight()}…';
  }
  return text;
}
