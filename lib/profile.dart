/// Player profile data, validation, and username rules.
///
/// This file is pure Dart so the rules can be tested without Firebase.
library;

const int usernameMinLength = 3;
const int usernameMaxLength = 20;
const int minAge = 10;
const int maxAge = 100;
const double minWeightKg = 25;
const double maxWeightKg = 300;
const double minHeightCm = 100;
const double maxHeightCm = 250;
const int minMaxPushups = 0;
const int maxMaxPushups = 500;

/// Choices shown on the profile form. [key] is the value saved in Firestore.
enum ProfileGender {
  woman('woman', 'Woman'),
  man('man', 'Man'),
  nonBinary('non_binary', 'Non-binary'),
  preferNotToSay('prefer_not_to_say', 'Prefer not to say');

  const ProfileGender(this.key, this.label);

  final String key;
  final String label;

  static ProfileGender? fromKey(Object? value) {
    for (final option in values) {
      if (option.key == value) return option;
    }
    return null;
  }
}

/// Raised when another player already owns the username.
class UsernameTakenException implements Exception {
  const UsernameTakenException();
}

/// A save failure with a message that is safe to show to the player.
class ProfileSaveException implements Exception {
  const ProfileSaveException(this.message);

  final String message;
}

final RegExp _usernamePattern = RegExp(r'^[A-Za-z0-9_]+$');
final RegExp _digitsPattern = RegExp(r'^\d+$');

/// Key used in the `usernames` collection. Usernames are unique regardless of
/// letter case.
String normalizeUsername(String raw) => raw.trim().toLowerCase();

String? validateUsername(String? raw) {
  final name = (raw ?? '').trim();
  if (name.isEmpty) return 'Pick a username.';
  if (name.length < usernameMinLength || name.length > usernameMaxLength) {
    return 'Use $usernameMinLength to $usernameMaxLength characters.';
  }
  if (!_usernamePattern.hasMatch(name)) {
    return 'Use only letters, numbers, and underscores.';
  }
  return null;
}

String? validateAge(String? raw) {
  final value = int.tryParse((raw ?? '').trim());
  if (value == null) return 'Type your age in years.';
  if (value < minAge || value > maxAge) {
    return 'Enter an age from $minAge to $maxAge.';
  }
  return null;
}

String? validateMaxPushups(String? raw) {
  final value = int.tryParse((raw ?? '').trim());
  if (value == null) return 'Type a whole number.';
  if (value < minMaxPushups || value > maxMaxPushups) {
    return 'Enter a number from $minMaxPushups to $maxMaxPushups.';
  }
  return null;
}

/// Reads a number typed with a dot or a comma as the decimal mark.
double? parseMeasurement(String raw) {
  final text = raw.trim().replaceAll(',', '.');
  if (text.isEmpty) return null;
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(text)) return null;
  return double.tryParse(text);
}

String? validateWeight(String? raw) {
  final value = parseMeasurement(raw ?? '');
  if (value == null) return 'Type your weight in kg.';
  if (value < minWeightKg || value > maxWeightKg) {
    return 'Enter a weight from ${minWeightKg.round()} to ${maxWeightKg.round()} kg.';
  }
  return null;
}

String? validateHeight(String? raw) {
  final value = parseMeasurement(raw ?? '');
  if (value == null) return 'Type your height in cm.';
  if (value < minHeightCm || value > maxHeightCm) {
    return 'Enter a height from ${minHeightCm.round()} to ${maxHeightCm.round()} cm.';
  }
  return null;
}

/// The answers the profile form sends to Firestore.
class ProfileDraft {
  const ProfileDraft({
    required this.username,
    required this.age,
    required this.gender,
    required this.weightKg,
    required this.heightCm,
    required this.maxPushups,
  });

  final String username;
  final int age;
  final ProfileGender gender;
  final double weightKg;
  final double heightCm;
  final int maxPushups;
}

/// A player's saved profile. Missing fields read as empty or zero so an old
/// account created before onboarding shows the profile form.
class PlayerProfile {
  const PlayerProfile({
    required this.uid,
    required this.email,
    required this.username,
    required this.age,
    required this.gender,
    required this.weightKg,
    required this.heightCm,
    required this.maxPushups,
    required this.elo,
    required this.wins,
    required this.losses,
  });

  final String uid;
  final String email;
  final String username;
  final int age;
  final ProfileGender? gender;
  final double weightKg;
  final double heightCm;
  final int maxPushups;
  final int elo;
  final int wins;
  final int losses;

  bool get isComplete {
    return validateUsername(username) == null &&
        age >= minAge &&
        age <= maxAge &&
        gender != null &&
        weightKg >= minWeightKg &&
        weightKg <= maxWeightKg &&
        heightCm >= minHeightCm &&
        heightCm <= maxHeightCm &&
        maxPushups >= minMaxPushups &&
        maxPushups <= maxMaxPushups;
  }

  ProfileDraft get draft => ProfileDraft(
    username: username,
    age: age,
    gender: gender ?? ProfileGender.preferNotToSay,
    weightKg: weightKg,
    heightCm: heightCm,
    maxPushups: maxPushups,
  );

  factory PlayerProfile.fromMap(String uid, Map<String, dynamic> data) {
    return PlayerProfile(
      uid: uid,
      email: _readString(data['email']),
      username: _readString(data['username']),
      age: _readInt(data['age']),
      gender: ProfileGender.fromKey(data['gender']),
      weightKg: _readDouble(data['weightKg']),
      heightCm: _readDouble(data['heightCm']),
      maxPushups: _readInt(data['maxPushups']),
      elo: _readInt(data['elo'], fallback: 1000),
      wins: _readInt(data['wins']),
      losses: _readInt(data['losses']),
    );
  }
}

String _readString(Object? value) => value is String ? value : '';

int _readInt(Object? value, {int fallback = 0}) {
  return value is num ? value.toInt() : fallback;
}

double _readDouble(Object? value) {
  return value is num ? value.toDouble() : 0;
}

/// True when [raw] is a whole number (used by the form).
bool isWholeNumber(String raw) => _digitsPattern.hasMatch(raw.trim());
