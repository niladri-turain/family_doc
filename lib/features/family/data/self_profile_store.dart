import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'models/relation.dart';

/// Your own name, date of birth and gender, saved on this phone only.
/// Edits to "Edit my details" stay here and are not sent to the server.
/// Tied to [mobile], so another account on the same phone never sees them.
class LocalSelfProfile {
  const LocalSelfProfile({
    required this.mobile,
    required this.fullName,
    required this.dateOfBirth,
    required this.gender,
  });

  final String mobile;
  final String fullName;
  final DateTime dateOfBirth;
  final Gender gender;

  Map<String, dynamic> toJson() => {
    'mobile': mobile,
    'fullName': fullName,
    'dateOfBirth': dateOfBirth.toIso8601String(),
    'gender': gender.name,
  };

  static LocalSelfProfile? fromJson(Map<String, dynamic> json) {
    final dob = DateTime.tryParse(json['dateOfBirth']?.toString() ?? '');
    final gender = Gender.fromApi(json['gender']?.toString());
    final mobile = json['mobile']?.toString();
    final name = json['fullName']?.toString();
    if (dob == null || gender == null || mobile == null || name == null) {
      return null;
    }
    return LocalSelfProfile(
      mobile: mobile,
      fullName: name,
      dateOfBirth: dob,
      gender: gender,
    );
  }
}

abstract class SelfProfileStore {
  Future<LocalSelfProfile?> load();
  Future<void> save(LocalSelfProfile profile);
  Future<void> clear();
}

/// Keeps `self_profile.json` in the app's documents folder.
class FileSelfProfileStore implements SelfProfileStore {
  Future<File> _file() async {
    final root = await getApplicationDocumentsDirectory();
    return File('${root.path}/self_profile.json');
  }

  @override
  Future<LocalSelfProfile?> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      final json = jsonDecode(await file.readAsString());
      return json is Map<String, dynamic>
          ? LocalSelfProfile.fromJson(json)
          : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(LocalSelfProfile profile) async {
    final file = await _file();
    await file.writeAsString(jsonEncode(profile.toJson()));
  }

  @override
  Future<void> clear() async {
    final file = await _file();
    if (await file.exists()) await file.delete();
  }
}

/// In-memory version for tests.
class MemorySelfProfileStore implements SelfProfileStore {
  LocalSelfProfile? _value;

  @override
  Future<LocalSelfProfile?> load() async => _value;

  @override
  Future<void> save(LocalSelfProfile profile) async => _value = profile;

  @override
  Future<void> clear() async => _value = null;
}
