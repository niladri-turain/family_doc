import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../../core/network/api_exception.dart';
import '../../data/family_service.dart';
import '../../data/models/family_member.dart';
import '../../data/models/relation.dart';
import '../../data/self_profile_store.dart';

/// Family members state. Screens read it with `context.watch<FamilyProvider>()`.
class FamilyProvider extends ChangeNotifier {
  FamilyProvider({required FamilyService service, SelfProfileStore? selfStore})
    : _service = service,
      _selfStore = selfStore ?? FileSelfProfileStore();

  final FamilyService _service;
  final SelfProfileStore _selfStore;

  /// Last 10 digits, so "+919876543210" and "9876543210" match.
  static String _tail(String? number) {
    final digits = (number ?? '').replaceAll(RegExp(r'\D'), '');
    return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
  }

  /// Applies this phone's saved edits to your own entry (Self).
  Future<FamilyMember> _withLocalSelf(FamilyMember m) async {
    if (!m.isSelf) return m;
    final local = await _selfStore.load();
    if (local == null || _tail(local.mobile) != _tail(m.mobile)) return m;
    return FamilyMember(
      id: m.id,
      fullName: local.fullName,
      relation: m.relation,
      dateOfBirth: local.dateOfBirth,
      gender: local.gender,
      mobile: m.mobile,
      photoUrl: m.photoUrl,
      documentCount: m.documentCount,
      createdAt: m.createdAt,
    );
  }

  /// Removes this phone's saved self details (used when the account is deleted).
  Future<void> forgetLocalSelf() => _selfStore.clear();

  List<FamilyMember> _members = [];
  List<FamilyMember> get members => _members;

  bool _hasLoaded = false;

  /// True after the first successful fetch.
  bool get hasLoaded => _hasLoaded;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  /// Error from the last fetch (shown with a Retry button).
  ApiException? _error;
  ApiException? get error => _error;

  String _query = '';
  String get query => _query;

  /// "Add family member" is only allowed after "Self" is added.
  bool get hasSelf => _members.any((m) => m.isSelf);

  int get totalDocuments => _members.fold(0, (sum, m) => sum + m.documentCount);

  /// Self first, then in the order the server returns them.
  List<FamilyMember> get filteredMembers {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _members;
    return _members
        .where(
          (m) =>
              m.fullName.toLowerCase().contains(q) ||
              m.relation.label.toLowerCase().contains(q),
        )
        .toList();
  }

  /// GET the member list (called when My Family opens and on pull-to-refresh).
  Future<void> fetchMembers() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final fetched = await _service.getMembers();
      _members = _selfFirst([for (final m in fetched) await _withLocalSelf(m)]);
      _hasLoaded = true;
    } on ApiException catch (e) {
      _error = e;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void search(String query) {
    _query = query;
    notifyListeners();
  }

  /// POST a new member. Throws [ApiException] with the server message.
  Future<FamilyMember> addMember({
    required Relation relation,
    required String fullName,
    required DateTime dateOfBirth,
    required Gender gender,
    String? mobile,
    File? photo,
  }) async {
    _isSaving = true;
    notifyListeners();
    try {
      final member = await _service.addMember(
        relation: relation,
        fullName: fullName.trim(),
        dateOfBirth: dateOfBirth,
        gender: gender,
        mobile: mobile,
        photo: photo,
      );
      _members = _selfFirst([..._members, member]);
      return member;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// PATCH an existing member. Throws [ApiException] with the server message.
  Future<FamilyMember> updateMember(
    FamilyMember member, {
    required Relation relation,
    required String fullName,
    required DateTime dateOfBirth,
    required Gender gender,
    String? mobile,
    File? photo,
    bool removePhoto = false,
  }) async {
    if (member.isSelf) {
      // Your own details stay on this phone; no server call. Keyed by the
      // account's number, so the saved edit shows again next time.
      final name = fullName.trim();
      await _selfStore.save(
        LocalSelfProfile(
          mobile: member.mobile ?? mobile ?? '',
          fullName: name,
          dateOfBirth: dateOfBirth,
          gender: gender,
        ),
      );
      final updated = FamilyMember(
        id: member.id,
        fullName: name,
        relation: member.relation,
        dateOfBirth: dateOfBirth,
        gender: gender,
        mobile: member.mobile,
        photoUrl: member.photoUrl,
        documentCount: member.documentCount,
        createdAt: member.createdAt,
      );
      _members = _selfFirst([
        for (final m in _members) m.id == member.id ? updated : m,
      ]);
      notifyListeners();
      return updated;
    }
    _isSaving = true;
    notifyListeners();
    try {
      final updated = await _service.updateMember(
        member.id,
        relation: relation,
        fullName: fullName.trim(),
        dateOfBirth: dateOfBirth,
        gender: gender,
        mobile: mobile,
        photo: photo,
        removePhoto: removePhoto,
      );
      _members = _selfFirst([
        for (final m in _members) m.id == member.id ? updated : m,
      ]);
      return updated;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Id of the member being deleted (to show a spinner on that row).
  int? _deletingId;
  int? get deletingId => _deletingId;

  /// DELETE a member. Throws [ApiException] with the server message.
  Future<void> deleteMember(FamilyMember member) async {
    _deletingId = member.id;
    notifyListeners();
    try {
      await _service.deleteMember(member.id);
      _members = _members.where((m) => m.id != member.id).toList();
    } on ApiException catch (e) {
      // Already gone on the server: drop it here too.
      if (e.statusCode == 404) {
        _members = _members.where((m) => m.id != member.id).toList();
      } else {
        rethrow;
      }
    } finally {
      _deletingId = null;
      notifyListeners();
    }
  }

  /// The "Self" member (used for the profile photo and name), if added.
  FamilyMember? get self {
    for (final m in _members) {
      if (m.isSelf) return m;
    }
    return null;
  }

  void clear() {
    _members = [];
    _hasLoaded = false;
    _query = '';
    notifyListeners();
  }

  static List<FamilyMember> _selfFirst(List<FamilyMember> list) => [
    ...list.where((m) => m.isSelf),
    ...list.where((m) => !m.isSelf),
  ];
}
