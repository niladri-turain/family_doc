import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Keeps the user's own profile photo on this phone only. It is never
/// uploaded, and it is removed on log out.
abstract class ProfilePhotoStore {
  /// The saved photo, or null when none is set.
  Future<File?> load();

  /// Replaces the saved photo with a copy of [source] and returns the copy.
  Future<File> save(File source);

  /// Deletes the saved photo, if any.
  Future<void> remove();
}

/// Stores the photo as `profile/photo_<time>.jpg` in the app's documents
/// folder. A new name each time means the image cache never shows an old
/// photo after a change.
class FileProfilePhotoStore implements ProfilePhotoStore {
  static const _folder = 'profile';

  Future<Directory> _dir() async {
    final root = await getApplicationDocumentsDirectory();
    return Directory('${root.path}/$_folder');
  }

  @override
  Future<File?> load() async {
    final dir = await _dir();
    if (!await dir.exists()) return null;
    final files = await dir
        .list()
        .where((e) => e is File && e.path.endsWith('.jpg'))
        .cast<File>()
        .toList();
    if (files.isEmpty) return null;
    files.sort((a, b) => b.path.compareTo(a.path));
    return files.first;
  }

  @override
  Future<File> save(File source) async {
    final dir = await _dir();
    await dir.create(recursive: true);
    final target = File(
      '${dir.path}/photo_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await source.copy(target.path);
    await _deleteOthers(dir, keep: target.path);
    return target;
  }

  @override
  Future<void> remove() async {
    final dir = await _dir();
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<void> _deleteOthers(Directory dir, {required String keep}) async {
    await for (final e in dir.list()) {
      if (e is File && e.path != keep) await e.delete();
    }
  }
}
