import 'dart:convert';
import 'dart:typed_data';

import 'package:family_doc/features/assistant/data/assistant_engine.dart';
import 'package:family_doc/features/assistant/data/gemini_assistant.dart';
import 'package:family_doc/features/categories/data/models/document_category.dart';
import 'package:family_doc/features/documents/data/models/saved_document.dart';
import 'package:family_doc/features/family/data/models/family_member.dart';
import 'package:family_doc/features/family/data/models/relation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

SavedDocument doc(
  String id,
  String name,
  String ext, {
  int member = 1,
  String type = 'Health Insurance',
}) => SavedDocument(
  id: id,
  memberId: member,
  categoryId: 5,
  customCategory: false,
  name: name,
  typeName: type,
  fileName: '$name.$ext',
  storedName: '$id/$name.$ext',
  size: 2000,
  createdAt: DateTime(2026, 11, 1),
  expiryDate: DateTime(2027, 3, 31),
);

void main() {
  final policy = doc('1', 'Health Policy', 'pdf');
  final rc = doc('2', 'RC', 'jpg', type: 'Registration Certificate');
  late List<Map<String, dynamic>> requests;
  late http.Response Function() respond;

  setUp(() {
    requests = [];
    respond = () => http.Response(
      jsonEncode({
        'status': 'completed',
        'steps': [
          {'type': 'thought', 'signature': 'abc'},
          {
            'type': 'model_output',
            'content': [
              {
                'type': 'text',
                'text':
                    '## What this document is\n**Health** policy\n* Sum insured: 5,00,000',
              },
            ],
          },
        ],
      }),
      200,
    );
  });

  GeminiAssistant engine() => GeminiAssistant(
    apiKey: 'test-key',
    retryDelay: Duration.zero,
    client: MockClient((req) async {
      expect(req.headers['x-goog-api-key'], 'test-key');
      expect(req.url.path, '/v1beta/interactions');
      requests.add(jsonDecode(req.body) as Map<String, dynamic>);
      return respond();
    }),
  );

  AssistantData data({
    List<SavedDocument> recent = const [],
    List<ChatTurn> history = const [],
    bool allow = true,
  }) => AssistantData(
    members: const [
      FamilyMember(id: 1, fullName: 'Niladri Roy', relation: Relation.self),
    ],
    categories: const [DocumentCategory(id: 5, name: 'Health')],
    documents: [policy, rc],
    recent: recent,
    history: history,
    readFile: (d) async =>
        Uint8List.fromList(utf8.encode('%PDF-1.4 ${d.name}')),
    allowCloud: () async => allow,
  );

  Map<String, dynamic> lastUserTurn() =>
      (requests.single['input'] as List).last as Map<String, dynamic>;

  test('explain sends the PDF itself and cleans the markdown', () async {
    final r = await engine().answer('explain my health policy', data());
    expect(r.fromAi, isTrue);
    expect(
      r.text,
      'What this document is\nHealth policy\n• Sum insured: 5,00,000',
    );
    expect(r.documents, [policy]);
    final parts = lastUserTurn()['content'] as List;
    expect((parts.first as Map)['text'], contains('Document: Health Policy'));
    expect((parts.first as Map)['text'], contains('Expiry date: 31 Mar 2027'));
    final file = parts[1] as Map;
    expect(file['type'], 'document');
    expect(file['mime_type'], 'application/pdf');
    expect(requests.single['model'], 'gemini-3.5-flash');
    expect(requests.single['store'], false);
    expect(requests.single['system_instruction'], contains('Family Docs'));
    expect(utf8.decode(base64Decode(file['data'] as String)), contains('%PDF'));
    expect((parts.last as Map)['text'], 'explain my health policy');
  });

  test(
    '"why" follow-up uses the document just shown and the chat so far',
    () async {
      final r = await engine().answer(
        'eta keno dorkar?',
        data(
          recent: [policy],
          history: const [
            ChatTurn(fromUser: false, text: 'Hi!'),
            ChatTurn(fromUser: true, text: 'show my health policy'),
            ChatTurn(fromUser: false, text: 'Here is your Health Policy.'),
          ],
        ),
      );
      expect(r.fromAi, isTrue);
      expect(r.suggestions.first, 'Eta keno dorkar?');
      final input = requests.single['input'] as List;
      // Starts with the user's turn, then the reply, then the question
      expect(input.map((c) => (c as Map)['type']), [
        'user_input',
        'model_output',
        'user_input',
      ]);
      final parts = lastUserTurn()['content'] as List;
      expect((parts.first as Map)['text'], contains('Health Policy'));
    },
  );

  test(
    'listing and expiry questions also go to Gemini, with every document',
    () async {
      final r = await engine().answer('show my documents', data());
      expect(r.fromAi, isTrue);
      final parts = lastUserTurn()['content'] as List;
      final summary = (parts.first as Map)['text'] as String;
      expect(summary, contains('- Health Policy'));
      expect(summary, contains('- RC'));
      expect(summary, contains('expires 31 Mar 2027'));
    },
  );

  test('saying no keeps the on-phone answer and sends nothing', () async {
    final r = await engine().answer('explain my RC', data(allow: false));
    expect(r.fromAi, isFalse);
    expect(r.text, contains('Here is everything about your RC'));
    expect(requests, isEmpty);
  });

  test('a Gemini error falls back with the reason', () async {
    respond = () => http.Response(
      jsonEncode({
        'error': {'message': 'API key not valid.'},
      }),
      400,
    );
    final r = await engine().explain(rc, data());
    expect(r.fromAi, isFalse);
    expect(r.text, contains('Here is everything about your RC'));
    expect(
      r.text,
      endsWith('(Gemini: API key not valid. Showing the on-phone answer.)'),
    );
    final parts = lastUserTurn()['content'] as List;
    expect((parts[1] as Map)['type'], 'image');
    expect((parts[1] as Map)['mime_type'], 'image/jpeg');
  });

  test('a busy model (503) moves on to the next one', () async {
    var calls = 0;
    respond = () => ++calls == 1
        ? http.Response(
            jsonEncode({
              'error': {
                'message': 'high demand',
                'code': 'service_unavailable',
              },
            }),
            503,
          )
        : http.Response(
            jsonEncode({
              'steps': [
                {
                  'type': 'model_output',
                  'content': [
                    {'type': 'text', 'text': 'Done'},
                  ],
                },
              ],
            }),
            200,
          );
    final r = await GeminiAssistant(
      apiKey: 'test-key',
      retryDelay: Duration.zero,
      model: 'gemini-3.8-flash',
      client: MockClient((req) async {
        requests.add(jsonDecode(req.body) as Map<String, dynamic>);
        return respond();
      }),
    ).explain(policy, data());
    expect(r.text, 'Done');
    expect(requests.map((r) => r['model']), [
      'gemini-3.8-flash',
      'gemini-3.5-flash',
    ]);
  });

  group('full text read at upload', () {
    final withText = policy.copyWith(
      aiText: 'POLICY NO: SHI/FF/2026/0048213\nSum insured Rs 5,00,000',
    );
    AssistantData withDoc({List<SavedDocument> recent = const []}) =>
        AssistantData(
          members: const [
            FamilyMember(
              id: 1,
              fullName: 'Niladri Roy',
              relation: Relation.self,
            ),
          ],
          categories: const [DocumentCategory(id: 5, name: 'Health')],
          documents: [withText, rc],
          recent: recent,
          // Only the document without saved text may be read as a file.
          readFile: (d) async {
            if (d.aiText != null) fail('the file must not be sent again');
            return Uint8List.fromList(utf8.encode('%PDF-1.4 rc'));
          },
          allowCloud: () async => true,
        );

    test(
      '"policy number" right after showing it: Gemini, from the saved text',
      () async {
        final r = await engine().answer(
          'policy number ta deo',
          withDoc(recent: [withText]),
        );
        expect(r.fromAi, isTrue);
        expect(r.documents, [withText]);
        final parts = lastUserTurn()['content'] as List;
        expect(
          parts.map((p) => (p as Map)['text']).join('\n'),
          contains('POLICY NO: SHI/FF/2026/0048213'),
        );
        expect((parts.last as Map)['text'], 'policy number ta deo');
      },
    );

    test('expiry questions use the full text of other documents too', () async {
      final r = await engine().answer('when does my RC expire', withDoc());
      expect(r.fromAi, isTrue);
      final parts = lastUserTurn()['content'] as List;
      expect(
        parts.map((p) => (p as Map)['text']).join('\n'),
        contains('POLICY NO: SHI/FF/2026/0048213'),
      );
      final system = requests.single['system_instruction'] as String;
      expect(system, contains('Today is'));
      expect(system, contains('one short line with just that value'));
    });

    test('a greeting with nothing shown makes no call', () async {
      final r = await engine().answer('hi', withDoc());
      expect(r.fromAi, isFalse);
      expect(requests, isEmpty);
    });

    test('readWhole sends the file once and returns its full text', () async {
      respond = () => http.Response(
        jsonEncode({
          'steps': [
            {'type': 'thought', 'signature': 'x'},
            {
              'type': 'model_output',
              'content': [
                {'type': 'text', 'text': 'POLICY NO: SHI/FF/2026/0048213'},
              ],
            },
          ],
        }),
        200,
      );
      final text = await engine().readWhole(
        policy,
        (_) async => Uint8List.fromList(utf8.encode('%PDF-1.4 full')),
      );
      expect(text, 'POLICY NO: SHI/FF/2026/0048213');
      final input = requests.single['input'] as List;
      final content = (input.single as Map)['content'] as List;
      expect((content[1] as Map)['type'], 'document');
      expect((content[1] as Map)['mime_type'], 'application/pdf');
      expect(requests.single['store'], false);
    });

    test(
      'readWhole gives null when Gemini fails, so the save still works',
      () async {
        respond = () => http.Response('{"error":{"message":"quota"}}', 429);
        final text = await engine().readWhole(
          policy,
          (_) async => Uint8List(4),
        );
        expect(text, isNull);
      },
    );
  });

  test(
    'every model busy: tries several rounds, then falls back with the reason',
    () async {
      respond = () => http.Response(
        jsonEncode({
          'error': {'message': 'high demand', 'code': 'service_unavailable'},
        }),
        503,
      );
      final r = await engine().explain(policy, data());
      expect(r.fromAi, isFalse);
      expect(
        r.text,
        endsWith('(Gemini: high demand Showing the on-phone answer.)'),
      );
      expect(requests.length, greaterThan(5));
    },
  );
}
