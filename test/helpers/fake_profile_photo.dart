import 'dart:io';

import 'package:family_doc/features/profile/data/profile_photo_store.dart';

/// Keeps the profile photo in memory instead of the phone's folder.
class MemoryProfilePhotoStore implements ProfilePhotoStore {
  File? saved;
  int saves = 0;

  @override
  Future<File?> load() async => saved;

  @override
  Future<File> save(File source) async {
    saves++;
    saved = source;
    return source;
  }

  @override
  Future<void> remove() async => saved = null;
}
