import 'package:family_doc/core/widgets/app_back_button.dart';
import 'package:family_doc/features/documents/data/file_actions.dart';
import 'package:family_doc/features/documents/data/models/document_type.dart';
import 'package:family_doc/features/documents/data/models/saved_document.dart';
import 'package:family_doc/features/documents/data/reading/document_reader.dart';
import 'package:cross_file/cross_file.dart';
import 'dart:convert';

import 'package:family_doc/app.dart';
import 'package:family_doc/core/di/service_locator.dart';
import 'package:family_doc/core/storage/api_cache.dart';
import 'package:family_doc/core/routes/app_routes.dart';
import 'package:family_doc/core/storage/token_storage.dart';
import 'package:family_doc/core/widgets/dashed_border_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:family_doc/features/family/data/self_profile_store.dart';
import 'helpers/fake_documents.dart';
import 'helpers/fake_profile_photo.dart';

/// Fake server for /users/me, /family-members and /auth/logout.
late MemoryDocumentStore savedDocs;
late FakeFileActions fileActions;
late FakeDocumentReader reader;
late MemoryApiCache apiCache;
late MemoryDocumentTypeStore savedTypes;
late FakeReminderService reminders;

class FakeServer {
  final members = <Map<String, dynamic>>[
    {
      'id': 3,
      'relation': 'self',
      'fullName': 'Rahul Sharma',
      'dateOfBirth': '1996-08-12',
      'gender': 'male',
      'photoUrl': null,
    },
    {
      'id': 4,
      'relation': 'father',
      'fullName': 'Sunil Sharma',
      'dateOfBirth': '1966-01-01',
      'gender': 'male',
      'photoUrl': null,
    },
  ];
  final userCategories = <Map<String, dynamic>>[];
  final calls = <String>[];

  final deletedBodies = <String>[];

  late final client = MockClient((req) async {
    calls.add('${req.method} ${req.url.path}');
    final path = req.url.path;
    if (path == '/api/v1/users/me') {
      if (req.method == 'DELETE') {
        deletedBodies.add(req.body);
        return http.Response(
          jsonEncode({'message': 'Account Successfully Deleted'}),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'user': {'id': 1, 'mobile': '+919876543210'},
        }),
        200,
      );
    }
    if (path == '/api/v1/family-members') {
      return http.Response(
        jsonEncode({'total': members.length, 'members': members}),
        200,
      );
    }
    if (req.method == 'DELETE' && path.startsWith('/api/v1/family-members/')) {
      final id = int.parse(path.split('/').last);
      members.removeWhere((m) => m['id'] == id);
      return http.Response('', 204);
    }
    if (path == '/api/v1/categories') {
      return http.Response(
        jsonEncode({
          'categories': [
            {'id': 3, 'name': 'Assets', 'description': 'Property,Vehicle'},
            {'id': 1, 'name': 'Education', 'description': 'Marksheet,Degree'},
            {'id': 2, 'name': 'Government', 'description': 'Aadhaar,Pan,Voter'},
            {'id': 5, 'name': 'Health', 'description': 'Reports,Insurance'},
          ],
        }),
        200,
      );
    }
    if (path.startsWith('/api/v1/user-categories/')) {
      final id = int.parse(path.split('/').last);
      final i = userCategories.indexWhere((c) => c['id'] == id);
      if (i < 0) return http.Response('', 404);
      if (req.method == 'DELETE') {
        userCategories.removeAt(i);
        return http.Response('', 204);
      }
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      userCategories[i] = {...userCategories[i], ...body};
      return http.Response(jsonEncode({'category': userCategories[i]}), 200);
    }
    if (path == '/api/v1/user-categories') {
      if (req.method == 'POST') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if (userCategories.any((c) => c['name'] == body['name'])) {
          return http.Response(
            jsonEncode({
              'error': {
                'code': 'CATEGORY_EXISTS',
                'message': 'A category with this name already exists',
              },
            }),
            409,
          );
        }
        final category = {'id': userCategories.length + 1, ...body};
        userCategories.add(category);
        return http.Response(jsonEncode({'category': category}), 201);
      }
      return http.Response(jsonEncode({'categories': userCategories}), 200);
    }
    if (path == '/api/v1/document-types') {
      final categoryId = req.url.queryParameters['categoryId'];
      return http.Response(
        jsonEncode({
          'documentTypes': categoryId != '1'
              ? []
              : [
                  {
                    'id': 11,
                    'name': 'Graduation Marksheet',
                    'categoryId': 1,
                    'sortOrder': 2,
                    'isActive': true,
                  },
                  {
                    'id': 12,
                    'name': 'Higher Secondary/12th Marksheet',
                    'categoryId': 1,
                    'sortOrder': 1,
                    'isActive': true,
                  },
                  {
                    'id': 13,
                    'name': 'Old type',
                    'categoryId': 1,
                    'sortOrder': 3,
                    'isActive': false,
                  },
                ],
        }),
        200,
      );
    }
    if (path == '/api/v1/auth/logout') {
      expect(jsonDecode(req.body)['refreshToken'], 'ref');
      return http.Response('', 204);
    }
    return http.Response('', 404);
  });
}

Future<FakeServer> openProfile(
  WidgetTester tester, {
  FakeServer? server,
  List<SavedDocument> savedBefore = const [],
  List<DocumentType> typesBefore = const [],
}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  FlutterSecureStorage.setMockInitialValues({});
  // package_info_plus
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/package_info'),
        (_) async => {
          'appName': 'family_doc',
          'packageName': 'x',
          'version': '1.0.0',
          'buildNumber': '1',
        },
      );
  server ??= FakeServer();
  savedDocs = MemoryDocumentStore()..documents.addAll(savedBefore);
  fileActions = FakeFileActions();
  reader = FakeDocumentReader();
  apiCache = MemoryApiCache();
  savedTypes = MemoryDocumentTypeStore()..types.addAll(typesBefore);
  reminders = FakeReminderService();
  await setupLocator(
    apiCache: apiCache,
    httpClient: server.client,
    documentStore: savedDocs,
    documentTypeStore: savedTypes,
    fileActions: fileActions,
    documentReader: reader,
    reminderService: reminders,
    profilePhotoStore: MemoryProfilePhotoStore(),
    selfProfileStore: MemorySelfProfileStore(),
  );
  await sl<TokenStorage>().saveTokens(accessToken: 'tok', refreshToken: 'ref');
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const FamilyDocApp(initialRoute: AppRoutes.profile));
  await tester.pumpAndSettle();
  return server;
}

void main() {
  testWidgets('delete account asks first, cancel keeps the account', (
    tester,
  ) async {
    await openProfile(tester);
    await tester.dragUntilVisible(
      find.text('Delete account'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.text('Delete your account?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Delete your account?'), findsNothing);
  });

  testWidgets('delete account calls the API, shows toast and goes to Welcome', (
    tester,
  ) async {
    final server = await openProfile(tester);
    await tester.dragUntilVisible(
      find.text('Delete account'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(server.deletedBodies, hasLength(1));
    expect(server.deletedBodies.single, contains('+919876543210'));
    expect(find.text('Account Successfully Deleted'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(find.text('Get started'), findsOneWidget);
  });

  testWidgets('shows phone, Self name and version', (tester) async {
    await openProfile(tester);
    expect(find.text('+91 98765 43210'), findsOneWidget);
    expect(find.text('Rahul Sharma'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Version 1.0.0 (1)'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    expect(find.text('Version 1.0.0 (1)'), findsOneWidget);
    expect(find.text('2 members in your family'), findsOneWidget);
  });

  testWidgets('delete member asks first, then calls DELETE', (tester) async {
    final server = await openProfile(tester);
    await tester.tap(find.text('Delete member'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete Sunil Sharma'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Sunil Sharma?'), findsOneWidget);

    // Cancel keeps the member
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(server.calls.where((c) => c.startsWith('DELETE')), isEmpty);

    await tester.tap(find.byTooltip('Delete Sunil Sharma'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(server.calls, contains('DELETE /api/v1/family-members/4'));
    expect(find.text('Sunil Sharma'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('log out asks first, revokes token, goes to Welcome', (
    tester,
  ) async {
    final server = await openProfile(tester);
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Log out?'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Log out'));
    await tester.pumpAndSettle();

    expect(server.calls, contains('POST /api/v1/auth/logout'));
    expect(await sl<TokenStorage>().hasToken, isFalse);
    expect(find.text('Get started'), findsOneWidget);
  });

  testWidgets('bottom navigation switches tabs without a back arrow', (
    tester,
  ) async {
    await openProfile(tester);
    expect(find.byType(BottomNavigationBar), findsOneWidget);
    // The Ask button is on every tab
    expect(find.byTooltip('Ask about your documents'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(BottomNavigationBar),
        matching: find.text('Family'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sunil Sharma'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(BottomNavigationBar),
        matching: find.text('Dashboard'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Total documents'), findsOneWidget);
    expect(find.text('Education'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    expect(find.byTooltip('Ask about your documents'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(BottomNavigationBar),
        matching: find.text('Profile'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Version 1.0.0 (1)'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    expect(find.text('Version 1.0.0 (1)'), findsOneWidget);
  });

  testWidgets(
    'dashboard: categories from the API, Self selected, switch member',
    (tester) async {
      final server = await openProfile(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(BottomNavigationBar),
          matching: find.text('Dashboard'),
        ),
      );
      await tester.pumpAndSettle();

      expect(server.calls, contains('GET /api/v1/categories'));
      // Sorted by id: Education, Government, Assets, Health
      final names = ['Education', 'Government', 'Assets', 'Health'];
      final ys = [for (final n in names) tester.getTopLeft(find.text(n)).dy];
      expect(ys[0], ys[1]);
      expect(ys[2], ys[3]);
      expect(ys[2], greaterThan(ys[0]));
      expect(find.text('No documents'), findsNWidgets(4));
      expect(find.text('in 4 categories'), findsOneWidget);
      expect(find.text('Nothing uploaded yet'), findsOneWidget);

      // Self is selected by default
      expect(find.text('Rahul Sharma'), findsOneWidget);
      expect(find.text('Sunil Sharma'), findsNothing);

      await tester.tap(find.text('Rahul Sharma'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sunil Sharma'));
      await tester.pumpAndSettle();
      expect(find.text('Sunil Sharma'), findsOneWidget);
      expect(find.text('Rahul Sharma'), findsNothing);
    },
  );

  testWidgets('add category: POST user-categories, card appears, count grows', (
    tester,
  ) async {
    final server = await openProfile(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(BottomNavigationBar),
        matching: find.text('Dashboard'),
      ),
    );
    await tester.pumpAndSettle();
    expect(server.calls, contains('GET /api/v1/user-categories'));
    expect(find.text('in 4 categories'), findsOneWidget);

    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    expect(find.text('New category'), findsOneWidget);

    // Name is required
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add category'));
    await tester.pump();
    expect(find.text('Enter a category name'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Papa');
    await tester.enterText(find.byType(TextField).last, 'Old papers');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add category'));
    await tester.pumpAndSettle();

    expect(server.calls, contains('POST /api/v1/user-categories'));
    expect(server.userCategories.single['name'], 'Papa');
    expect(server.userCategories.single['description'], 'Old papers');
    expect(find.text('New category'), findsNothing); // sheet closed
    expect(find.text('Papa'), findsOneWidget);
    expect(find.text('in 5 categories'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    // Same name again → server error shown under the name field
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Papa');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add category'));
    await tester.pumpAndSettle();
    expect(
      find.text('A category with this name already exists'),
      findsOneWidget,
    );
    expect(find.text('New category'), findsOneWidget);
  });

  testWidgets('only custom categories can be edited and deleted', (
    tester,
  ) async {
    final server = FakeServer();
    server.userCategories.add({
      'id': 1,
      'name': 'Papa',
      'description': 'Old papers',
    });
    await openProfile(tester, server: server);
    await tester.tap(
      find.descendant(
        of: find.byType(BottomNavigationBar),
        matching: find.text('Dashboard'),
      ),
    );
    await tester.pumpAndSettle();

    // Dotted border + menu only on the user's category
    expect(
      find.ancestor(
        of: find.text('Papa'),
        matching: find.byType(DashedBorderBox),
      ),
      findsOneWidget,
    );
    expect(
      find.ancestor(
        of: find.text('Education'),
        matching: find.byType(DashedBorderBox),
      ),
      findsNothing,
    );
    expect(find.byTooltip('Edit or delete Papa'), findsOneWidget);
    expect(find.byTooltip('Edit or delete Education'), findsNothing);
    expect(find.text('in 5 categories'), findsOneWidget);

    // Edit → PATCH
    await tester.ensureVisible(find.byTooltip('Edit or delete Papa'));
    await tester.tap(find.byTooltip('Edit or delete Papa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit category'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ElevatedButton, 'Save changes'), findsOneWidget);
    expect(find.text('Old papers'), findsOneWidget); // prefilled
    await tester.enterText(find.byType(TextField).first, 'Papa docs');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save changes'));
    await tester.pumpAndSettle();
    expect(server.calls, contains('PATCH /api/v1/user-categories/1'));
    expect(find.text('Papa docs'), findsOneWidget);

    // Delete → confirm → DELETE
    await tester.ensureVisible(find.byTooltip('Edit or delete Papa docs'));
    await tester.tap(find.byTooltip('Edit or delete Papa docs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete category'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Papa docs?'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(server.calls, contains('DELETE /api/v1/user-categories/1'));
    expect(find.text('Papa docs'), findsNothing);
    expect(find.text('in 4 categories'), findsOneWidget);
  });

  Future<void> openEducation(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byType(BottomNavigationBar),
        matching: find.text('Dashboard'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Education'));
    await tester.pumpAndSettle();
  }

  Finder inSheet(String text) =>
      find.descendant(of: find.byType(BottomSheet), matching: find.text(text));

  testWidgets('category tap opens its documents with the type filter', (
    tester,
  ) async {
    final server = await openProfile(tester);
    await openEducation(tester);

    expect(
      server.calls.where((c) => c == 'GET /api/v1/document-types').length,
      1,
    );
    expect(find.text('Rahul Sharma · 0 documents'), findsOneWidget);
    expect(find.text('No education documents yet'), findsOneWidget);
    // Active types only, as chips in sortOrder
    expect(find.text('Old type'), findsNothing);
    final hs = tester.getTopLeft(find.text('Higher Secondary/12th Marksheet'));
    final grad = tester.getTopLeft(find.text('Graduation Marksheet'));
    expect(hs.dx < grad.dx || hs.dy < grad.dy, isTrue);

    // Open the dropdown and pick a type
    await tester.tap(find.text('All types'));
    await tester.pumpAndSettle();
    expect(find.text('All types'), findsNWidgets(2));
    await tester.tap(find.text('Graduation Marksheet').first);
    await tester.pumpAndSettle();
    expect(find.text('No Graduation Marksheet yet'), findsOneWidget);

    // Back to all types
    await tester.tap(find.text('Graduation Marksheet').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('All types').last);
    await tester.pumpAndSettle();
    expect(find.text('No education documents yet'), findsOneWidget);
  });

  testWidgets('search finds documents by name, type or file type', (
    tester,
  ) async {
    await openProfile(
      tester,
      savedBefore: [
        SavedDocument(
          id: 'pdf',
          memberId: 3,
          categoryId: 1,
          customCategory: false,
          typeName: 'Graduation Marksheet',
          name: 'Final Result',
          fileName: 'result.pdf',
          storedName: 'pdf/Final Result.pdf',
          size: 10,
          createdAt: DateTime(2025),
        ),
        SavedDocument(
          id: 'png',
          memberId: 3,
          categoryId: 1,
          customCategory: false,
          name: 'Lamp Bill',
          fileName: 'bill.png',
          storedName: 'png/Lamp Bill.png',
          size: 10,
          createdAt: DateTime(2025),
        ),
      ],
    );
    await openEducation(tester);
    expect(find.text('Final Result'), findsOneWidget);
    expect(find.text('Lamp Bill'), findsOneWidget);

    final search = find.byType(TextField);
    await tester.enterText(search, 'pdf');
    await tester.pumpAndSettle();
    expect(find.text('Final Result'), findsOneWidget);
    expect(find.text('Lamp Bill'), findsNothing);

    await tester.enterText(search, 'marksheet');
    await tester.pumpAndSettle();
    expect(find.text('Final Result'), findsOneWidget);
    expect(find.text('Lamp Bill'), findsNothing);

    await tester.enterText(search, 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matches for "zzz"'), findsOneWidget);
    expect(find.text('Final Result'), findsNothing);
  });

  testWidgets('add your own document type: popup, list, upload, kept, remove', (
    tester,
  ) async {
    await openProfile(tester);
    await openEducation(tester);

    // Dropdown → "+ Add new type" → popup
    await tester.tap(find.text('All types'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add new type'));
    await tester.pumpAndSettle();
    expect(find.text('Add document type'), findsOneWidget);
    expect(
      find.text('It will show in Education for every member.'),
      findsOneWidget,
    );
    final field = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(EditableText),
    );

    // Empty and duplicate names are refused
    await tester.tap(find.text('Add type'));
    await tester.pump();
    expect(find.text('Enter a type name'), findsOneWidget);
    await tester.enterText(field, '  graduation   marksheet ');
    await tester.tap(find.text('Add type'));
    await tester.pump();
    expect(
      find.text('"graduation marksheet" is already in Education'),
      findsOneWidget,
    );

    await tester.enterText(field, '10th Admit Card');
    await tester.tap(find.text('Add type'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(savedTypes.types.single.name, '10th Admit Card');
    expect(savedTypes.types.single.categoryId, 1);
    // Picked right away, and listed after the server's types
    expect(find.text('No 10th Admit Card yet'), findsOneWidget);
    await tester.tap(find.text('10th Admit Card').first);
    await tester.pumpAndSettle();
    final diploma = tester.getTopLeft(find.text('Graduation Marksheet').last);
    final mine = tester.getTopLeft(find.text('10th Admit Card').last);
    expect(mine.dy > diploma.dy, isTrue);
    await tester.tap(find.text('All types').last);
    await tester.pumpAndSettle();

    // Upload with it; a second own type can be added from the upload form
    await tester.tap(find.text('Upload document'));
    await tester.pumpAndSettle();
    await tester.tap(inSheet('Choose a type'));
    await tester.pumpAndSettle();
    expect(inSheet('10th Admit Card'), findsOneWidget);
    await tester.tap(inSheet('10th Admit Card'));
    await tester.pumpAndSettle();
    fileActions.nextFile = XFile.fromData(
      Uint8List(100),
      name: 'admit.pdf',
      path: '/picked/admit.pdf',
      length: 100,
    );
    await tester.tap(inSheet('Files / PDF'));
    await tester.pumpAndSettle();
    await tester.tap(inSheet('Save to Education'));
    await tester.pumpAndSettle();
    final saved = savedDocs.documents.single;
    expect(saved.typeName, '10th Admit Card');
    expect(saved.typeId, savedTypes.types.single.id);

    // Remove: asks first; the saved document keeps its type name
    await tester.tap(find.text('All types (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove 10th Admit Card'));
    await tester.pumpAndSettle();
    expect(find.text('Remove "10th Admit Card"?'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(savedTypes.types, isEmpty);
    expect(savedDocs.documents.single.typeName, '10th Admit Card');
  });

  testWidgets('own types saved before show after the app starts again', (
    tester,
  ) async {
    await openProfile(
      tester,
      typesBefore: const [
        DocumentType(
          id: -5,
          name: 'Sports Certificate',
          categoryId: 1,
          isCustom: true,
        ),
        // Another category's type stays there
        DocumentType(id: -6, name: 'Bike Loan', categoryId: 3, isCustom: true),
      ],
    );
    await openEducation(tester);
    await tester.tap(find.text('All types'));
    await tester.pumpAndSettle();
    expect(find.text('Sports Certificate'), findsWidgets);
    expect(find.text('Bike Loan'), findsNothing);
  });

  testWidgets('upload a file: listed for that member, opens, shares, deletes', (
    tester,
  ) async {
    await openProfile(tester);
    await openEducation(tester);

    await tester.tap(find.text('Upload document'));
    await tester.pumpAndSettle();
    expect(find.text('Upload to Education'), findsOneWidget);
    expect(find.text('For Rahul Sharma'), findsOneWidget);

    // Nothing filled in → all three errors
    await tester.tap(find.text('Save to Education'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a document type'), findsOneWidget);
    expect(find.text('Enter a document name'), findsOneWidget);
    expect(
      find.text('Add a file from Camera, Gallery or Files'),
      findsOneWidget,
    );

    // Type fills the name
    await tester.tap(inSheet('Choose a type'));
    await tester.pumpAndSettle();
    await tester.tap(inSheet('Graduation Marksheet'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<EditableText>(
            find
                .descendant(
                  of: find.byType(BottomSheet),
                  matching: find.byType(EditableText),
                )
                .first,
          )
          .controller
          .text,
      'Graduation Marksheet',
    );

    fileActions.nextFile = XFile.fromData(
      Uint8List(1536),
      name: 'bsc_marksheet.pdf',
      path: '/picked/bsc_marksheet.pdf',
      length: 1536,
    );
    await tester.tap(inSheet('Files / PDF'));
    await tester.pumpAndSettle();
    expect(fileActions.picked, [FileSource.files]);
    // Saved with the typed name, not the picked file's name
    expect(inSheet('Graduation Marksheet.pdf'), findsOneWidget);
    expect(inSheet('2 KB · renamed from bsc_marksheet.pdf'), findsOneWidget);
    await tester.enterText(
      find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(EditableText),
          )
          .first,
      'BSc: Final/Marks',
    );
    await tester.pump();
    expect(inSheet('BSc_ Final_Marks.pdf'), findsOneWidget);

    await tester.tap(inSheet('Save to Education'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(savedDocs.documents.single.memberId, 3);
    expect(savedDocs.documents.single.typeId, 11);

    // In the list
    expect(find.text('Rahul Sharma · 1 document'), findsOneWidget);
    expect(find.text('All types (1)'), findsOneWidget);
    expect(find.text('2 KB · Today'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);

    await tester.tap(find.text('2 KB · Today'));
    await tester.pumpAndSettle();
    expect(fileActions.opened, ['/docs/1/BSc_ Final_Marks.pdf']);
    await tester.tap(find.byTooltip('Share BSc: Final/Marks'));
    await tester.pumpAndSettle();
    expect(fileActions.shared, ['/docs/1/BSc_ Final_Marks.pdf']);

    // ⋮ → Rename: new name in the list and on the file
    await tester.tap(find.byTooltip('More for BSc: Final/Marks'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(EditableText),
      ),
      'B.Sc Final Marksheet',
    );
    await tester.pump();
    expect(inSheet('File name: B.Sc Final Marksheet.pdf'), findsOneWidget);
    await tester.tap(find.text('Save name'));
    await tester.pumpAndSettle();
    expect(find.text('B.Sc Final Marksheet'), findsOneWidget);
    expect(savedDocs.documents.single.storedName, '1/B.Sc Final Marksheet.pdf');

    // Dashboard counts it for Rahul only
    await tester.tap(find.byType(AppBackButton));
    await tester.pumpAndSettle();
    expect(find.text('1 document'), findsOneWidget);
    await tester.tap(find.text('Rahul Sharma'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sunil Sharma'));
    await tester.pumpAndSettle();
    expect(find.text('No documents'), findsNWidgets(4));
    await tester.tap(find.text('Sunil Sharma'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rahul Sharma'));
    await tester.pumpAndSettle();

    // Long press selects; tap toggles; bottom button shares the selection
    await tester.tap(find.text('Education'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('2 KB · Today'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Upload document'), findsNothing);
    expect(find.byTooltip('Share B.Sc Final Marksheet'), findsNothing);
    await tester.tap(find.text('2 KB · Today'));
    await tester.pumpAndSettle();
    expect(find.text('Upload document'), findsOneWidget);
    await tester.longPress(find.text('2 KB · Today'));
    await tester.pumpAndSettle();
    fileActions.shared.clear();
    await tester.tap(find.text('Share 1 document'));
    await tester.pumpAndSettle();
    expect(fileActions.shared, ['/docs/1/B.Sc Final Marksheet.pdf']);
    expect(fileActions.opened, hasLength(1));
    expect(find.text('Upload document'), findsOneWidget);

    // ⋮ → Delete → confirm
    await tester.tap(find.byTooltip('More for B.Sc Final Marksheet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(savedDocs.documents, isEmpty);
    expect(find.text('No education documents yet'), findsOneWidget);
  });

  testWidgets(
    'photo upload reads the expiry date, reminds, and chat finds it',
    (tester) async {
      // Left on the phone by a member who is no longer in My Family:
      // never in chat or reminders.
      await openProfile(
        tester,
        savedBefore: [
          SavedDocument(
            id: 'old',
            memberId: 99,
            categoryId: 1,
            customCategory: false,
            name: 'Graduation Marksheet',
            fileName: 'old.png',
            storedName: 'old/Graduation Marksheet.png',
            size: 10,
            createdAt: DateTime(2025),
            expiryDate: DateTime(2031, 1, 1),
          ),
        ],
      );
      await openEducation(tester);

      await tester.tap(find.text('Upload document'));
      await tester.pumpAndSettle();
      await tester.tap(inSheet('Choose a type'));
      await tester.pumpAndSettle();
      await tester.tap(inSheet('Graduation Marksheet'));
      await tester.pumpAndSettle();
      expect(
        inSheet('Add it to get a reminder before it expires.'),
        findsOneWidget,
      );

      reader.next = DocumentScan(
        text: 'University of Calcutta\nValid till 13/03/2031',
        expiryDate: DateTime(2031, 3, 13),
      );
      fileActions.nextFile = XFile.fromData(
        Uint8List(2048),
        name: 'marks.jpg',
        path: '/picked/marks.jpg',
        length: 2048,
      );
      await tester.tap(inSheet('Gallery'));
      await tester.pumpAndSettle();
      expect(reader.read_, ['marks.jpg']);
      expect(inSheet('13 Mar 2031'), findsOneWidget);
      expect(
        inSheet('Found in the document. Please check it.'),
        findsOneWidget,
      );

      await tester.tap(inSheet('Save to Education'));
      await tester.pumpAndSettle();
      final saved = savedDocs.documents.last;
      expect(saved.expiryDate, DateTime(2031, 3, 13));
      expect(saved.text, contains('University of Calcutta'));
      expect(find.text('Expires 13 Mar 2031'), findsOneWidget);

      // Reminders: 30, 7, 1 day before and on the day, for "your" document
      expect(reminders.scheduled.map((r) => r.title), [
        'Graduation Marksheet expires in 30 days',
        'Graduation Marksheet expires in 7 days',
        'Graduation Marksheet expires tomorrow',
        'Graduation Marksheet expires today',
      ]);
      expect(
        reminders.scheduled.first.body,
        'Your Graduation Marksheet is valid until 13 Mar 2031. '
        'Renew it in time.',
      );

      // Chat from the Family tab
      await tester.tap(find.byType(AppBackButton));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(BottomNavigationBar),
          matching: find.text('Family'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ask'));
      await tester.pumpAndSettle();
      expect(find.text('Ask DMS'), findsOneWidget);
      expect(find.textContaining('I can find your family'), findsOneWidget);

      // The keyboard's send key sends (not a new line)
      await tester.enterText(
        find.byType(TextField),
        'amar marksheet kobe expire hobe?',
      );
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Tomar Graduation Marksheet 13 Mar 2031 e expire hobe',
        ),
        findsOneWidget,
      );
      // One card: the old member's marksheet is not offered
      expect(find.text('Graduation Marksheet'), findsOneWidget);
      expect(find.text('Rahul Sharma (you)'), findsOneWidget); // not "old"
      await tester.tap(find.text('Rahul Sharma (you)'));
      await tester.pumpAndSettle();
      expect(fileActions.opened, ['/docs/1/Graduation Marksheet.jpg']);

      await tester.enterText(find.byType(TextField), "Show Baba's documents");
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(
        find.text("No documents saved in Sunil Sharma's documents yet."),
        findsOneWidget,
      );
    },
  );
}
