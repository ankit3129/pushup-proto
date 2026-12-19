import 'package:flutter_test/flutter_test.dart';
import 'package:pushup_proto/profile.dart';

void main() {
  group('username rules', () {
    test('accepts letters, numbers, and underscores', () {
      expect(validateUsername('ankit_3129'), isNull);
      expect(validateUsername('A'), isNotNull);
      expect(validateUsername('a' * 20), isNull);
      expect(validateUsername('a' * 21), isNotNull);
    });

    test('rejects empty, short, and spaced names', () {
      expect(validateUsername(''), 'Pick a username.');
      expect(validateUsername('   '), 'Pick a username.');
      expect(validateUsername('ab'), isNotNull);
      expect(validateUsername('ankit raj'), isNotNull);
      expect(validateUsername('ankit-raj'), isNotNull);
    });

    test('normalizes for the unique key', () {
      expect(normalizeUsername('  Ankit_3129 '), 'ankit_3129');
      expect(normalizeUsername('ANKIT'), normalizeUsername('ankit'));
    });
  });

  group('baseline rules', () {
    test('age', () {
      expect(validateAge('10'), isNull);
      expect(validateAge('24'), isNull);
      expect(validateAge('100'), isNull);
      expect(validateAge('9'), isNotNull);
      expect(validateAge('101'), isNotNull);
      expect(validateAge(''), isNotNull);
      expect(validateAge('abc'), isNotNull);
    });

    test('weight accepts dot or comma decimals and checks the range', () {
      expect(validateWeight('25'), isNull);
      expect(validateWeight('72.5'), isNull);
      expect(validateWeight('72,5'), isNull);
      expect(validateWeight('300'), isNull);
      expect(validateWeight('24.9'), isNotNull);
      expect(validateWeight('300.1'), isNotNull);
      expect(validateWeight(''), isNotNull);
      expect(validateWeight('72.5.1'), isNotNull);
      expect(parseMeasurement('72,5'), 72.5);
    });

    test('height checks the range', () {
      expect(validateHeight('100'), isNull);
      expect(validateHeight('178'), isNull);
      expect(validateHeight('250'), isNull);
      expect(validateHeight('99'), isNotNull);
      expect(validateHeight('251'), isNotNull);
      expect(validateHeight('tall'), isNotNull);
    });

    test('max push-ups allows zero and checks the range', () {
      expect(validateMaxPushups('0'), isNull);
      expect(validateMaxPushups('32'), isNull);
      expect(validateMaxPushups('500'), isNull);
      expect(validateMaxPushups('-1'), isNotNull);
      expect(validateMaxPushups('501'), isNotNull);
      expect(validateMaxPushups(''), isNotNull);
      expect(validateMaxPushups('ten'), isNotNull);
    });
  });

  group('PlayerProfile', () {
    Map<String, dynamic> savedMap() => {
      'email': 'player@example.com',
      'username': 'Ankit_3129',
      'age': 24,
      'gender': 'man',
      'weightKg': 72.5,
      'heightCm': 178.0,
      'maxPushups': 32,
      'elo': 1042,
      'wins': 3,
      'losses': 1,
    };

    test('reads a complete profile', () {
      final profile = PlayerProfile.fromMap('uid-1', savedMap());
      expect(profile.isComplete, isTrue);
      expect(profile.username, 'Ankit_3129');
      expect(profile.gender, ProfileGender.man);
      expect(profile.weightKg, 72.5);
      expect(profile.elo, 1042);
      expect(profile.wins, 3);
      expect(profile.losses, 1);
    });

    test('zero max push-ups is a valid answer', () {
      final profile = PlayerProfile.fromMap('uid-1', {
        ...savedMap(),
        'maxPushups': 0,
      });
      expect(profile.isComplete, isTrue);
    });

    test('an old account without answers needs setup', () {
      final profile = PlayerProfile.fromMap('uid-1', {
        'email': 'player@example.com',
        'elo': 1000,
        'wins': 0,
        'losses': 0,
      });
      expect(profile.isComplete, isFalse);
      expect(profile.elo, 1000);
      expect(profile.username, '');
      expect(profile.gender, isNull);
    });

    test('missing Elo starts at 1000', () {
      final profile = PlayerProfile.fromMap('uid-1', {});
      expect(profile.elo, 1000);
    });

    test('rejects unknown gender and out-of-range values', () {
      expect(
        PlayerProfile.fromMap('uid-1', {
          ...savedMap(),
          'gender': 'unknown',
        }).isComplete,
        isFalse,
      );
      expect(
        PlayerProfile.fromMap('uid-1', {...savedMap(), 'age': 5}).isComplete,
        isFalse,
      );
      expect(
        PlayerProfile.fromMap('uid-1', {
          ...savedMap(),
          'weightKg': 0,
        }).isComplete,
        isFalse,
      );
    });

    test('draft keeps the saved answers', () {
      final profile = PlayerProfile.fromMap('uid-1', savedMap());
      final draft = profile.draft;
      expect(draft.username, 'Ankit_3129');
      expect(draft.age, 24);
      expect(draft.gender, ProfileGender.man);
      expect(draft.weightKg, 72.5);
      expect(draft.heightCm, 178.0);
      expect(draft.maxPushups, 32);
    });

    test('gender keys map back to choices', () {
      for (final option in ProfileGender.values) {
        expect(ProfileGender.fromKey(option.key), option);
      }
      expect(ProfileGender.fromKey('other'), isNull);
      expect(ProfileGender.fromKey(null), isNull);
    });
  });
}
