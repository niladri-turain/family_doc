import 'dart:convert';
import 'dart:io';

import 'package:family_doc/core/network/api_client.dart';
import 'package:family_doc/core/storage/api_cache.dart';
import 'package:family_doc/core/storage/token_storage.dart';
import 'package:family_doc/features/documents/data/document_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Tokens extends TokenStorage {
  @override
  Future<String?> get accessToken async => 'test-token';
}

void main() {
  late Directory dir;
  late File file;
  final sent = <http.Request>[];

  setUp(() {
    sent.clear();
    dir = Directory.systemTemp.createTempSync();
    file = File('${dir.path}/my file.pdf')..writeAsStringSync('%PDF-test');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  DocumentService service() => DocumentService(
    ApiClient(
      tokenStorage: _Tokens(),
      client: MockClient((request) async {
        sent.add(request);
        return http.Response(jsonEncode({'document': {}}), 201);
      }),
    ),
    MemoryApiCache(),
  );

  test('POSTs the fields and file as multipart', () async {
    await service().upload(
      familyMemberId: 1,
      documentTypeId: 12,
      title: 'my file',
      filePath: file.path,
      expiryDate: DateTime(2030, 8, 2),
    );

    final request = sent.single;
    expect(request.method, 'POST');
    expect(request.url.path, '/api/v1/documents');
    expect(request.headers['Authorization'], 'Bearer test-token');
    expect(request.body, contains('name="familyMemberId"'));
    expect(request.body, contains('name="documentTypeId"'));
    expect(request.body, contains('name="expiryDate"'));
    expect(request.body, contains('2030-08-02'));
    expect(request.body, contains('name="file"; filename="my file.pdf"'));
    expect(request.body, contains('application/pdf'));
  });

  test('leaves out expiryDate when there is none', () async {
    await service().upload(
      familyMemberId: 1,
      documentTypeId: 12,
      title: 'my file',
      filePath: file.path,
    );

    expect(sent.single.body, isNot(contains('expiryDate')));
  });
}
