import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_toast.dart';

/// Opens the Cloud storage terms. The agree checkbox unlocks only after the
/// user scrolls to the end of the terms. Submit only closes the sheet for
/// now; the upload itself is not built yet.
Future<void> showCloudStorageSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const _CloudStorageSheet(),
  );
}

class _CloudStorageSheet extends StatefulWidget {
  const _CloudStorageSheet();

  @override
  State<_CloudStorageSheet> createState() => _CloudStorageSheetState();
}

class _CloudStorageSheetState extends State<_CloudStorageSheet> {
  final _scroll = ScrollController();
  bool _readToEnd = false;
  bool _agree = false;
  bool _showCategory = false;

  static const _terms = [
    'Cloud Storage and Synchronisation (Strictly Opt-In)',
    'Cloud Sync is off by default. It is switched on only when you explicitly grant permission within the App.',
    'When you enable Cloud Sync:',
    '• Your selected profiles and documents are encrypted during transmission and stored on our servers in encrypted format.',
    '• Your data is held on multi-server infrastructure (see Section 7.1).',
    '• Cloud-synced data enables browser access and access from other devices.',
    '• You can choose what is synchronised. Where the App offers per-profile or per-document control, you may sync some items and keep others local-only.',
    'You remain in sole control. You can disable Cloud Sync at any time. On disabling, we stop further synchronisation. You may also request deletion of your cloud-stored copy (see Section 14 and our Data Deletion Instructions).',
    'We do not access the contents of your cloud-stored documents except:',
    '• to deliver the service you requested (for example, storing, syncing, retrieving),',
    '• to investigate security incidents or abuse, in a limited and logged manner,',
    '• to comply with a valid legal obligation (Section 11.3), or',
    '• where you have separately authorised the AI Assistant.',
    'Cloud storage is hosted with reputable infrastructure providers under contractual confidentiality and security obligations. Hosting location: [Region(s), e.g. India / Mumbai].',
  ];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_checkEnd);
    // Short text fits on screen: nothing to scroll, so it counts as read.
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkEnd());
  }

  void _checkEnd() {
    if (_readToEnd || !_scroll.hasClients) return;
    final pos = _scroll.position;
    if (pos.maxScrollExtent <= 0 || pos.pixels >= pos.maxScrollExtent - 8) {
      setState(() => _readToEnd = true);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Closes the sheet and shows an animated "Coming soon" toast.
  void _submit(BuildContext context) {
    showAppToast(context, 'Coming soon', icon: Icons.schedule_rounded);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.85;
    return SafeArea(
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Cloud storage', style: AppTextStyles.title),
              const SizedBox(height: 14),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Scrollbar(
                    controller: _scroll,
                    child: SingleChildScrollView(
                      controller: _scroll,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in _terms)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(line, style: AppTextStyles.small),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (!_readToEnd)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Scroll to the end to continue.',
                    style: AppTextStyles.caption,
                  ),
                ),
              const SizedBox(height: 6),
              CheckboxListTile(
                value: _agree,
                onChanged: _readToEnd
                    ? (v) => setState(() => _agree = v ?? false)
                    : null,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppColors.primary,
                title: const Text(
                  'I agree to upload my documents to cloud storage',
                ),
              ),
              CheckboxListTile(
                value: _showCategory,
                onChanged: (v) => setState(() => _showCategory = v ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppColors.primary,
                title: const Text('Show category'),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    disabledBackgroundColor: AppColors.border,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _agree ? () => _submit(context) : null,
                  child: const Text('Submit'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
