import '../../documents/data/models/saved_document.dart';
import '../../documents/data/reading/expiry_date_finder.dart';
import '../../documents/presentation/document_format.dart';
import '../../family/data/models/family_member.dart';
import 'assistant_engine.dart';

/// What a kind of document is, for "explain it in full".
class _Kind {
  const _Kind({
    required this.words,
    required this.en,
    required this.bn,
    required this.tipEn,
    required this.tipBn,
    this.neverExpires = false,
  });

  /// Matched against the document's name, type, category and file name.
  final List<String> words;
  final String en;
  final String bn;
  final String tipEn;
  final String tipBn;

  /// Aadhaar, PAN, marksheets…: no expiry date to add.
  final bool neverExpires;
}

const _kinds = <_Kind>[
  _Kind(
    words: ['aadhaar', 'aadhar', 'adhar', 'uidai'],
    en:
        'Aadhaar is the 12-digit identity number given by UIDAI. It is '
        'accepted as proof of identity and address: bank accounts, SIM '
        'cards, PAN, gas connections and government schemes.',
    bn:
        'Aadhaar holo UIDAI er deya 12 digit er identity number. Eta '
        'identity ar address proof hisebe chole: bank account, SIM, PAN, '
        'gas connection ar sorkari schemes e lage.',
    tipEn:
        'Aadhaar does not expire, but keep your mobile number and address '
        'updated on it. Share a masked copy where possible.',
    tipBn:
        'Aadhaar expire hoy na, kintu mobile number ar address update '
        'rakho. Jekhane parbe masked copy share koro.',
    neverExpires: true,
  ),
  _Kind(
    words: ['pan', 'permanent account'],
    en:
        'PAN is the 10-character Permanent Account Number from the Income '
        'Tax Department. It is needed for income tax returns, bank '
        'accounts, investments and large purchases.',
    bn:
        'PAN holo Income Tax Department er 10 character er Permanent '
        'Account Number. Income tax return, bank account, investment ar '
        'boro kenakatay lage.',
    tipEn: 'PAN does not expire. Make sure it is linked with Aadhaar.',
    tipBn: 'PAN expire hoy na. Aadhaar er sathe link ache kina dekhe nao.',
    neverExpires: true,
  ),
  _Kind(
    words: ['voter', 'epic', 'election'],
    en:
        'The Voter ID (EPIC) card from the Election Commission lets you vote '
        'and also works as identity proof.',
    bn:
        'Voter ID (EPIC) card Election Commission er deya. Eta diye vote '
        'dewa jay, ar identity proof hisebeo chole.',
    tipEn: 'It does not expire. Update the address on it if you move.',
    tipBn: 'Eta expire hoy na. Bari bodlale address update koro.',
    neverExpires: true,
  ),
  _Kind(
    words: ['passport'],
    en:
        'A passport is issued by the Ministry of External Affairs for '
        'travel abroad. It is also strong proof of identity, date of birth '
        'and address.',
    bn:
        'Passport Ministry of External Affairs er deya, bidesh jawar jonno. '
        'Identity, jonmo tarikh ar address er strong proof o.',
    tipEn:
        'Adult passports are valid for 10 years. Many countries need at '
        'least 6 months of validity left, so renew early.',
    tipBn:
        'Adult der passport 10 bochor valid. Onek desh e kompokkhe 6 mash '
        'meyad baki thakte hoy, tai age theke renew koro.',
  ),
  _Kind(
    words: ['driving', 'licence', 'license', 'dl'],
    en:
        'A driving licence from the RTO allows you to drive the vehicle '
        'classes printed on it, and works as identity proof.',
    bn:
        'Driving licence RTO theke dewa hoy. Ete lekha gari gulo chalanor '
        'onumoti dey, ar identity proof hisebeo chole.',
    tipEn:
        'It is usually valid for 20 years or until age 50, then needs '
        'renewal. Renew before the expiry date to avoid a fine.',
    tipBn:
        'Sadharonoto 20 bochor ba 50 boyos porjonto valid, tarpor renew '
        'korte hoy. Fine erate expiry r age renew koro.',
  ),
  _Kind(
    words: ['rc', 'registration certificate', 'vehicle registration'],
    en:
        'The RC (Registration Certificate) proves your vehicle is registered '
        'with the RTO and shows the owner, vehicle number, engine and '
        'chassis numbers.',
    bn:
        'RC (Registration Certificate) prove kore je gari RTO te register '
        'kora. Ete owner, gari r number, engine ar chassis number thake.',
    tipEn:
        'A private vehicle RC is valid for 15 years, then it must be '
        'renewed. Keep it with you while driving.',
    tipBn:
        'Private gari r RC 15 bochor valid, tarpor renew korte hoy. Gari '
        'chalanor somoy sathe rakho.',
  ),
  _Kind(
    words: ['puc', 'pollution'],
    en:
        'The PUC (Pollution Under Control) certificate shows your vehicle '
        'passed the emission test.',
    bn:
        'PUC (Pollution Under Control) certificate dekhay je gari emission '
        'test e pass koreche.',
    tipEn:
        'It is valid for a few months to a year. Driving without a valid '
        'PUC can be fined.',
    tipBn:
        'Eta koyek mash theke 1 bochor valid. Valid PUC chara gari chalale '
        'fine hote pare.',
  ),
  _Kind(
    words: ['insurance', 'policy', 'bima', 'beema'],
    en:
        'An insurance policy document shows who and what is covered, the '
        'sum insured, the premium and the policy period.',
    bn:
        'Insurance policy te lekha thake ke ba ki cover hocche, sum '
        'insured, premium ar policy r meyad.',
    tipEn:
        'Renew before the policy ends: a gap can lose benefits like '
        'no-claim bonus or waiting-period credit.',
    tipBn:
        'Policy shesh howar age renew koro: gap hole no-claim bonus ba '
        'waiting period er subidha chole jete pare.',
  ),
  _Kind(
    words: ['birth', 'janma', 'jonmo'],
    en:
        'A birth certificate is the official record of birth: name, date '
        'and place of birth, and parents\' names. It is the base proof of '
        'date of birth for school, passport and more.',
    bn:
        'Birth certificate holo jonmer sorkari record: naam, jonmo tarikh, '
        'jaiga ar baba-mar naam. School, passport egulote date of birth er '
        'mul proof.',
    tipEn: 'It does not expire. Check that the spelling of names is right.',
    tipBn: 'Eta expire hoy na. Naam er banan thik ache kina dekhe nao.',
    neverExpires: true,
  ),
  _Kind(
    words: ['marksheet', 'mark sheet', 'marks', 'result', 'grade'],
    en:
        'A marksheet lists the subjects, marks or grades and the result of '
        'an exam. It is needed for admissions, jobs and exams that ask for '
        'eligibility.',
    bn:
        'Marksheet e exam er subject, number ba grade ar result lekha '
        'thake. Admission, chakri ar onno exam er eligibility te lage.',
    tipEn: 'It does not expire. Keep the original safe and use copies.',
    tipBn: 'Eta expire hoy na. Original jotno kore rakho, copy use koro.',
    neverExpires: true,
  ),
  _Kind(
    words: ['degree', 'diploma', 'certificate', 'graduation', 'postgraduate'],
    en:
        'A degree, diploma or certificate shows a course you completed and '
        'when. Employers and universities ask for it.',
    bn:
        'Degree, diploma ba certificate dekhay kon course kobe shesh '
        'korecho. Chakri ar university te chay.',
    tipEn: 'It does not expire. Keep the original safe and use copies.',
    tipBn: 'Eta expire hoy na. Original jotno kore rakho, copy use koro.',
    neverExpires: true,
  ),
  _Kind(
    words: ['ration'],
    en:
        'A ration card lists the family members of a household and lets '
        'them buy subsidised food grains. It also works as address proof.',
    bn:
        'Ration card e poribarer sodosyo der naam thake, ar kom dame khaddo '
        'shoshyo kena jay. Address proof hisebeo chole.',
    tipEn: 'Keep the member list updated when the family changes.',
    tipBn: 'Poribare kau joge ba bad gele member list update koro.',
    neverExpires: true,
  ),
  _Kind(
    words: ['deed', 'property', 'land', 'khatian', 'porcha', 'mutation'],
    en:
        'A property document proves who owns a house or land, with its '
        'location and area.',
    bn:
        'Property document prove kore bari ba jomi kar naame, kothay ar '
        'koto jaiga.',
    tipEn:
        'It does not expire. Keep the originals safe; banks and courts ask '
        'for them.',
    tipBn:
        'Eta expire hoy na. Original jotno kore rakho; bank ar court e '
        'chay.',
    neverExpires: true,
  ),
  _Kind(
    words: ['passbook', 'bank', 'cheque', 'statement'],
    en:
        'A bank document shows the account holder, account number, IFSC '
        'and branch, or the transactions in the account.',
    bn:
        'Bank document e account holder, account number, IFSC ar branch, '
        'ba account er lenden lekha thake.',
    tipEn:
        'Never share it with the OTP or PIN, and share only with people '
        'you trust.',
    tipBn:
        'OTP ba PIN er sathe kokhono share korbe na, ar shudhu bisshasto '
        'lok ke dao.',
    neverExpires: true,
  ),
  _Kind(
    words: [
      'report',
      'prescription',
      'medical',
      'blood',
      'test',
      'scan',
      'xray',
      'discharge',
    ],
    en:
        'A medical document records a test, a doctor\'s advice or a '
        'hospital stay. Doctors use it to see your history.',
    bn:
        'Medical document e test, daktarer poramorsho ba hospital e thakar '
        'record thake. Daktar history bujhte eta dekhen.',
    tipEn:
        'I can show what is written, but I can\'t read medical results for '
        'you. Ask your doctor what the values mean.',
    tipBn:
        'Ki lekha ache dekhate pari, kintu medical result er mane ami bolte '
        'parbo na. Value gulo r mane daktar ke jiggesh koro.',
    neverExpires: true,
  ),
];

/// Builds the "explain it in full" answer for one saved document, from
/// what is saved about it and the text read from its photo. Nothing is
/// guessed: details that aren't on the phone are said to be missing.
class DocumentExplainer {
  const DocumentExplainer(this.data, this.now, {this.banglish = false});

  final AssistantData data;
  final DateTime now;
  final bool banglish;

  String _t(String en, String bn) => banglish ? bn : en;

  AssistantReply explain(SavedDocument d) {
    final member = data.memberOf(d);
    final kind = _kindOf(d);
    final lines = <String>[
      _t(
        'Here is everything about ${_owner(member)} ${d.name}:',
        '${_capital(_ownerBn(member))} ${d.name} er puro details:'.trim(),
      ),
      '',
      _t('What it is', 'Eta ki'),
      kind == null
          ? _t(
              'This is a ${_typeOrCategory(d)} document. I don\'t have a '
                  'general description for it, but here is what is saved.',
              'Eta ekta ${_typeOrCategory(d)} document. Er general bornona '
                  'amar kache nei, tobe ja save ache ta niche dilam.',
            )
          : _t(kind.en, kind.bn),
      '',
      _t('Saved details', 'Save kora details'),
      '• ${_t('Belongs to', 'Kar')}: ${_memberLine(member)}',
      '• ${_t('Category', 'Category')}: ${_where(d)}',
      '• ${_t('File', 'File')}: ${d.displayFileName} · '
          '${formatFileSize(d.size)}',
      '• ${_t('Saved on', 'Save hoyeche')}: ${formatDate(d.createdAt)}',
      '',
      _t('Validity', 'Meyad'),
      '• ${_validity(d, kind)}',
      ..._readSection(d),
      if (kind != null) ...[
        '',
        _t('Good to know', 'Jene rakho'),
        '• ${_t(kind.tipEn, kind.tipBn)}',
      ],
    ];
    return AssistantReply(
      text: lines.join('\n').trim(),
      documents: [d],
      kind: ReplyKind.explain,
      suggestions: [
        if (d.expiryDate == null && !(kind?.neverExpires ?? false))
          _t('How do I add an expiry date?', 'Expiry date kibhabe dibo?'),
      ],
    );
  }

  // ───── Pieces ─────

  _Kind? _kindOf(SavedDocument d) {
    final strong = ' ${d.name} ${d.typeName ?? ''} '.toLowerCase();
    final weak = ' ${data.categoryOf(d)} ${d.fileName} '.toLowerCase();
    for (final haystack in [strong, weak]) {
      final words = haystack.split(RegExp(r'[^a-z0-9]+'));
      for (final k in _kinds) {
        final hit = k.words.any(
          (w) => w.contains(' ') ? haystack.contains(w) : words.contains(w),
        );
        if (hit) return k;
      }
    }
    return null;
  }

  String _typeOrCategory(SavedDocument d) {
    final type = d.typeName;
    if (type != null && type.isNotEmpty) return type;
    final category = data.categoryOf(d);
    return category.isEmpty ? _t('saved', 'save kora') : category;
  }

  String _where(SavedDocument d) {
    final category = data.categoryOf(d);
    final type = d.typeName;
    return [
      if (category.isNotEmpty) category,
      if (type != null && type.isNotEmpty) type,
    ].join(' › ').ifEmpty(_t('Not set', 'Dewa nei'));
  }

  String _memberLine(FamilyMember? m) {
    if (m == null) return _t('Unknown', 'Jana nei');
    final dob = m.dateOfBirth;
    return [
      '${m.fullName} (${m.isSelf ? _t('you', 'tumi') : m.relation.label})',
      if (dob != null) '${_t('born', 'jonmo')} ${formatDate(dob)}',
    ].join(', ');
  }

  String _validity(SavedDocument d, _Kind? kind) {
    final e = d.expiryDate;
    final days = d.daysToExpiry(now);
    if (e == null || days == null) {
      if (kind?.neverExpires ?? false) {
        return _t(
          'This kind of document doesn\'t expire.',
          'Ei dhoroner document expire hoy na.',
        );
      }
      return _t(
        'No expiry date saved. Add it from ⋮ → Add expiry date and I\'ll '
            'remind you before it ends.',
        'Kono expiry date save kora nei. ⋮ → Add expiry date e dile shesh '
            'howar age mone koriye debo.',
      );
    }
    final date = formatDate(e);
    if (days < 0) {
      return _t(
        'Expired on $date, ${-days} days ago. Renew it soon.',
        '$date e expire hoye geche, ${-days} din age. Taratari renew koro.',
      );
    }
    final when = switch (days) {
      0 => _t('today', 'aaj'),
      1 => _t('tomorrow', 'kal'),
      _ => _t('in $days days', '$days din baki'),
    };
    return _t('Valid until $date ($when).', '$date porjonto valid ($when).');
  }

  /// Numbers and dates found in the photo's text, then the text itself.
  List<String> _readSection(SavedDocument d) {
    final text = (d.text ?? '').trim();
    if (text.isEmpty) {
      return [
        '',
        _t('Written on it', 'Ete ki lekha'),
        d.isImage
            ? _t(
                '• I couldn\'t read any text from this photo. Open it to see '
                    'the details.',
                '• Ei photo theke kono lekha porte parini. Details dekhte '
                    'file ta open koro.',
              )
            : _t(
                '• I can read text only from photos (JPG, PNG). This is a '
                    '${d.extension.toUpperCase()}, so open it to see what is '
                    'written. Saving a photo of it lets me read it.',
                '• Ami shudhu photo (JPG, PNG) theke lekha porte pari. Eta '
                    '${d.extension.toUpperCase()}, tai lekha dekhte open koro. '
                    'Er ekta photo save korle ami porte parbo.',
              ),
      ];
    }
    final facts = _facts(text);
    final preview = _preview(text);
    return [
      if (facts.isNotEmpty) ...[
        '',
        _t('Read from the document', 'Document theke pora'),
        for (final f in facts) '• $f',
      ],
      '',
      _t('Text on it', 'Ete ja lekha ache'),
      preview,
      _t(
        '(Read on this phone from the photo, so check the original for '
            'exact spellings.)',
        '(Phone ei photo theke pora, tai thik banan er jonno original '
            'dekhe nio.)',
      ),
    ];
  }

  List<String> _facts(String text) {
    final facts = <String>[];
    final seen = <String>{};
    void add(String label, String? value) {
      if (value == null) return;
      final v = value.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (v.isEmpty || !seen.add('$label|$v')) return;
      facts.add('$label: $v');
    }

    final upper = text.toUpperCase();
    add(
      _t('Aadhaar number', 'Aadhaar number'),
      RegExp(r'\b\d{4}\s\d{4}\s\d{4}\b').firstMatch(text)?.group(0),
    );
    add(
      _t('PAN', 'PAN'),
      RegExp(r'\b[A-Z]{5}\d{4}[A-Z]\b').firstMatch(upper)?.group(0),
    );
    add(
      _t('Vehicle number', 'Gari r number'),
      RegExp(
        r'\b[A-Z]{2}[\s-]?\d{1,2}[\s-]?[A-Z]{1,3}[\s-]?\d{4}\b',
      ).firstMatch(upper)?.group(0),
    );
    add(
      _t('Licence number', 'Licence number'),
      RegExp(
        r'\b[A-Z]{2}[\s-]?\d{2}[\s-]?\d{11}\b',
      ).firstMatch(upper)?.group(0),
    );
    add(
      _t('Voter ID number', 'Voter ID number'),
      RegExp(r'\b[A-Z]{3}\d{7}\b').firstMatch(upper)?.group(0),
    );
    add(
      _t('Passport number', 'Passport number'),
      RegExp(r'\b[A-Z][1-9]\d{6}\b').firstMatch(upper)?.group(0),
    );
    for (final (label, pattern) in [
      (_t('Policy number', 'Policy number'), r'POLICY\s*(?:NO|NUMBER)'),
      (_t('Roll number', 'Roll number'), r'ROLL\s*(?:NO|NUMBER)'),
      (
        _t('Registration number', 'Registration number'),
        r'REG(?:ISTRATION|N)?\.?\s*(?:NO|NUMBER)',
      ),
      (_t('Certificate number', 'Certificate number'), r'CERTIFICATE\s*NO'),
    ]) {
      add(
        label,
        RegExp(
          '$pattern\\.?\\s*[:\\-]?\\s*([A-Z0-9][A-Z0-9/\\-]{3,})',
        ).firstMatch(upper)?.group(1),
      );
    }
    add(
      _t('Percentage', 'Percentage'),
      RegExp(r'\b\d{2,3}(?:\.\d{1,2})?\s?%').firstMatch(text)?.group(0),
    );

    for (final line in text.split('\n')) {
      final dates = ExpiryDateFinder.datesIn(line);
      if (dates.isEmpty) continue;
      final l = line.toLowerCase();
      final label = RegExp(r'birth|dob|d\.o\.b|জন্ম').hasMatch(l)
          ? _t('Date of birth', 'Jonmo tarikh')
          : RegExp(r'issue|issued|date of reg').hasMatch(l)
          ? _t('Issued on', 'Issue hoyeche')
          : RegExp(r'valid|expir|upto|up to|till').hasMatch(l)
          ? _t('Valid till (as printed)', 'Valid (jemon lekha)')
          : _t('Date on it', 'Tarikh');
      for (final date in dates) {
        add(label, formatDate(date));
      }
    }
    return facts.take(10).toList();
  }

  /// First lines of the text, enough to read what it is.
  static String _preview(String text) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.length > 1)
        .take(12)
        .toList();
    var out = lines.map((l) => '  $l').join('\n');
    if (out.length > 600) out = '${out.substring(0, 600).trimRight()}…';
    return out;
  }

  String _owner(FamilyMember? m) {
    if (m == null) return 'the';
    return m.isSelf ? 'your' : "${m.fullName}'s";
  }

  String _ownerBn(FamilyMember? m) {
    if (m == null) return '';
    return m.isSelf ? 'tomar' : '${m.fullName}-er';
  }

  static String _capital(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
