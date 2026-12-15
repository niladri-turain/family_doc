import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:family_doc/core/constants/app_colors.dart';
import 'package:family_doc/features/family/presentation/widgets/member_avatar.dart';
import 'package:family_doc/features/profile/presentation/providers/profile_photo_provider.dart';
import 'package:provider/provider.dart';

import 'helpers/fake_profile_photo.dart';

void main() {
  avatarTests();
  test('no photo until one is saved', () async {
    final store = MemoryProfilePhotoStore();
    final provider = ProfilePhotoProvider(store: store);
    await provider.load();
    expect(provider.photo, isNull);
  });

  test('change saves the photo and notifies listeners', () async {
    final store = MemoryProfilePhotoStore();
    final provider = ProfilePhotoProvider(store: store);
    var notified = 0;
    provider.addListener(() => notified++);

    final file = File('photo.jpg');
    await provider.change(file);

    expect(provider.photo, file);
    expect(store.saves, 1);
    expect(notified, 1);
  });

  test('a saved photo is shown again after the app starts', () async {
    final store = MemoryProfilePhotoStore()..saved = File('old.jpg');
    final provider = ProfilePhotoProvider(store: store);
    await provider.load();
    expect(provider.photo?.path, 'old.jpg');
  });

  test('remove clears the photo from memory and from the store', () async {
    final store = MemoryProfilePhotoStore();
    final provider = ProfilePhotoProvider(store: store);
    await provider.change(File('photo.jpg'));
    await provider.remove();
    expect(provider.photo, isNull);
    expect(store.saved, isNull);
  });

  test('a read error means no photo instead of a crash', () async {
    final provider = ProfilePhotoProvider(store: _BrokenStore());
    await provider.load();
    expect(provider.photo, isNull);
  });
}

class _BrokenStore extends MemoryProfilePhotoStore {
  @override
  Future<File?> load() async => throw const FileSystemException('locked');
}

void avatarTests() {
  testWidgets('Self avatar shows the saved profile photo everywhere', (
    tester,
  ) async {
    final store = MemoryProfilePhotoStore()..saved = File('me.jpg');
    final photos = ProfilePhotoProvider(store: store);
    await photos.load();

    Widget app(bool isSelf) =>
        ChangeNotifierProvider<ProfilePhotoProvider>.value(
          value: photos,
          child: MaterialApp(
            home: Scaffold(
              body: MemberAvatar(
                initials: 'RS',
                color: const CategoryColor(
                  AppColors.primary,
                  AppColors.primarySoft,
                ),
                isSelf: isSelf,
              ),
            ),
          ),
        );

    await tester.pumpWidget(app(true));
    expect(find.byType(Image), findsOneWidget);

    // Other members keep their own initials / server photo.
    await tester.pumpWidget(app(false));
    expect(find.byType(Image), findsNothing);
    expect(find.text('RS'), findsOneWidget);
  });
}
