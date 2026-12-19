import 'package:flutter_test/flutter_test.dart';
import 'package:pushup_proto/update_check.dart';

void main() {
  group('version parsing and compare', () {
    test('reads common tag shapes', () {
      expect(parseVersion('v0.5.1'), [0, 5, 1]);
      expect(parseVersion('0.5'), [0, 5]);
      expect(parseVersion('v0.5.1+6'), [0, 5, 1]);
      expect(parseVersion('0.5.1-beta.1'), [0, 5, 1]);
      expect(parseVersion('V1.2.3.4'), [1, 2, 3, 4]);
    });

    test('rejects tags that are not versions', () {
      expect(parseVersion(''), isNull);
      expect(parseVersion('v'), isNull);
      expect(parseVersion('latest'), isNull);
      expect(parseVersion('1'), isNull);
      expect(parseVersion('1.x'), isNull);
      expect(parseVersion('1..2'), isNull);
      expect(parseVersion('1.2.3.4.5'), isNull);
    });

    test('compares numbers, not text', () {
      expect(compareVersions('v0.5.1', '0.5.0'), greaterThan(0));
      expect(compareVersions('v0.10.0', '0.9.9'), greaterThan(0));
      expect(compareVersions('0.5', '0.5.0'), 0);
      expect(compareVersions('v0.5.0+5', '0.5.0'), 0);
      expect(compareVersions('0.4.9', '0.5.0'), lessThan(0));
    });

    test('isNewerVersion only fires for a valid newer release', () {
      expect(isNewerVersion('v0.5.1', '0.5.0'), isTrue);
      expect(isNewerVersion('v0.5.0', '0.5.0'), isFalse);
      expect(isNewerVersion('v0.4.0', '0.5.0'), isFalse);
      expect(isNewerVersion('v0.5.0', '0.5.0+5'), isFalse);
      expect(isNewerVersion('v0.5.1+6', '0.5.0+5'), isTrue);
      expect(isNewerVersion('latest', '0.5.0'), isFalse);
      expect(isNewerVersion('v0.5.1', 'dev'), isFalse);
    });
  });

  group('release payload', () {
    Map<String, dynamic> payload({
      String tag = 'v0.5.1',
      List<Map<String, dynamic>>? assets,
    }) => {
      'tag_name': tag,
      'html_url': 'https://github.com/ankit3129/pushup-proto/releases/tag/$tag',
      'body': '  New player card and update prompt.  ',
      'assets':
          assets ??
          [
            {
              'name': 'pushup-counter-prototype.apk',
              'browser_download_url':
                  'https://github.com/ankit3129/pushup-proto/releases/download/$tag/pushup-counter-prototype.apk',
              'size': 117002455,
            },
          ],
    };

    test('finds the APK asset and release notes', () {
      final release = releaseFromJson(payload())!;
      expect(release.tagName, 'v0.5.1');
      expect(release.version, '0.5.1');
      expect(release.hasApk, isTrue);
      expect(release.downloadUrl, contains('pushup-counter-prototype.apk'));
      expect(release.apkSizeBytes, 117002455);
      expect(release.notes, 'New player card and update prompt.');
      expect(release.releaseUrl, contains('/releases/tag/v0.5.1'));
    });

    test('uses the named APK even when another asset comes first', () {
      final release = releaseFromJson(
        payload(
          assets: [
            {
              'name': 'other.apk',
              'browser_download_url': 'https://example.com/other.apk',
              'size': 10,
            },
            {
              'name': 'pushup-counter-prototype.apk',
              'browser_download_url': 'https://example.com/right.apk',
              'size': 20,
            },
          ],
        ),
      )!;
      expect(release.apkUrl, 'https://example.com/right.apk');
      expect(release.apkSizeBytes, 20);
    });

    test('falls back to another APK name', () {
      final release = releaseFromJson(
        payload(
          assets: [
            {
              'name': 'app-release.apk',
              'browser_download_url': 'https://example.com/app-release.apk',
              'size': 99,
            },
          ],
        ),
      )!;
      expect(release.apkUrl, 'https://example.com/app-release.apk');
    });

    test('falls back to the release page when no APK is attached', () {
      final release = releaseFromJson(payload(assets: []))!;
      expect(release.hasApk, isFalse);
      expect(release.apkUrl, isNull);
      expect(release.downloadUrl, release.releaseUrl);
    });

    test('ignores bad payloads and non-version tags', () {
      expect(
        releaseFromJson({'tag_name': 'latest', 'html_url': 'https://x'}),
        isNull,
      );
      expect(releaseFromJson({'tag_name': 'v0.5.1'}), isNull);
      expect(releaseFromJson({'tag_name': 5, 'html_url': 'https://x'}), isNull);
      expect(
        releaseFromJson({'tag_name': 'v0.5.1', 'html_url': 'ftp://x'}),
        isNull,
      );
    });
  });

  group('display helpers', () {
    test('formats download sizes', () {
      expect(formatFileSize(117002455), '112 MB');
      expect(formatFileSize((5.5 * 1024 * 1024).round()), '5.5 MB');
      expect(formatFileSize(2048), '2 KB');
      expect(formatFileSize(0), '');
    });

    test('cleans Markdown from release notes', () {
      const raw =
          '**Prototype** release `v0.5.1`.\n\n- Player card\n- Update prompt';
      expect(
        cleanReleaseNotes(raw),
        'Prototype release v0.5.1.\n\n• Player card\n• Update prompt',
      );
      expect(cleanReleaseNotes('   '), '');
    });

    test('shortens long release notes', () {
      final long = List.filled(40, 'push-ups').join(' ');
      final cleaned = cleanReleaseNotes(long, maxChars: 40);
      expect(cleaned.length, lessThanOrEqualTo(41));
      expect(cleaned.endsWith('…'), isTrue);
    });
  });
}
