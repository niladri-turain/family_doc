import 'dart:typed_data';

import '../../categories/data/models/document_category.dart';
import '../../documents/data/models/saved_document.dart';
import '../../family/data/models/family_member.dart';

/// Everything the assistant may look at. It all stays on the phone.
class AssistantData {
  const AssistantData({
    required this.documents,
    required this.members,
    this.categories = const [],
    this.recent = const [],
    this.history = const [],
    this.readFile,
    this.allowCloud,
  });

  /// Earlier messages in this chat, oldest first (not the current one).
  final List<ChatTurn> history;

  /// The saved file's bytes, so an AI model can read the PDF or photo.
  final Future<Uint8List?> Function(SavedDocument document)? readFile;

  /// Asks the user before a document leaves the phone. Null = allowed.
  final Future<bool> Function()? allowCloud;

  /// Documents in the chat's last answer, for follow-ups such as
  /// "explain this" or "eta kobe expire hobe".
  final List<SavedDocument> recent;

  final List<SavedDocument> documents;
  final List<FamilyMember> members;
  final List<DocumentCategory> categories;

  FamilyMember? memberOf(SavedDocument d) {
    for (final m in members) {
      if (m.id == d.memberId) return m;
    }
    return null;
  }

  String categoryOf(SavedDocument d) {
    for (final c in categories) {
      if (c.id == d.categoryId && c.isCustom == d.customCategory) {
        return c.name;
      }
    }
    return '';
  }
}

/// One message in the chat, for follow-up questions.
class ChatTurn {
  const ChatTurn({required this.fromUser, required this.text});

  final bool fromUser;
  final String text;
}

/// What kind of answer the on-phone assistant gave.
enum ReplyKind {
  /// Found documents, dates, lists…
  answer,

  /// Everything about one document.
  explain,

  /// It didn't understand, or found nothing for the words asked.
  notUnderstood,
}

/// One answer: text, the documents it is about (shown as cards that open
/// or share the file) and follow-up questions to tap.
class AssistantReply {
  const AssistantReply({
    required this.text,
    this.documents = const [],
    this.suggestions = const [],
    this.kind = ReplyKind.answer,
    this.fromAi = false,
  });

  final String text;
  final List<SavedDocument> documents;
  final List<String> suggestions;
  final ReplyKind kind;

  /// Written by the AI model (Gemini), shown with a small label.
  final bool fromAi;
}

/// Answers a question about the family's documents. [LocalAssistant]
/// works offline on the phone; an on-device language model can implement
/// this too and use the same chat screen.
abstract class AssistantEngine {
  Future<AssistantReply> answer(
    String question,
    AssistantData data, {
    DateTime? now,
  });

  /// Everything about one document ("explain it in full").
  Future<AssistantReply> explain(
    SavedDocument document,
    AssistantData data, {
    DateTime? now,
    bool banglish = false,
  });
}
