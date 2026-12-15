import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../data/profile_photo_store.dart';

/// The user's own profile photo kept on this phone.
class ProfilePhotoProvider extends ChangeNotifier {
  ProfilePhotoProvider({required ProfilePhotoStore store}) : _store = store;

  final ProfilePhotoStore _store;
  File? _photo;

  /// The saved photo, or null when none is set.
  File? get photo => _photo;

  /// Reads the saved photo at app start. A read error means no photo.
  Future<void> load() async {
    try {
      _photo = await _store.load();
    } catch (e) {
      debugPrint('Profile photo could not be read: $e');
      _photo = null;
    }
    notifyListeners();
  }

  /// Saves [source] as the profile photo. Throws if the file cannot be saved.
  Future<void> change(File source) async {
    _photo = await _store.save(source);
    notifyListeners();
  }

  /// Removes the profile photo from the phone.
  Future<void> remove() async {
    await _store.remove();
    _photo = null;
    notifyListeners();
  }
}
