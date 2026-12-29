import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/services/image_service.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_toast.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../../family/presentation/providers/family_provider.dart';
import '../../family/presentation/widgets/member_avatar.dart';
import 'providers/profile_photo_provider.dart';
import 'widgets/cloud_storage_sheet.dart';
import 'widgets/profile_menu_tile.dart';

/// Profile: photo (your own photo saved on this phone, else the Self
/// member's photo, else default), phone number from
/// /users/me, Delete member, Log out and the app version.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String? _version;
  bool _loggingOut = false;
  bool _deletingAccount = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    PackageInfo.fromPlatform().then((info) {
      if (mounted) {
        setState(() => _version = '${info.version} (${info.buildNumber})');
      }
    });
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    final family = context.read<FamilyProvider>();
    if (!family.hasLoaded) family.fetchMembers();
    try {
      await auth.loadProfile();
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await _logout(askFirst: false, expired: true);
      } else if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _logout({bool askFirst = true, bool expired = false}) async {
    if (askFirst) {
      final ok = await showAppConfirmDialog(
        context,
        title: 'Log out?',
        message: 'You will need your mobile number to log in again.',
        confirmLabel: 'Log out',
        icon: Icons.logout_rounded,
      );
      if (!ok || !mounted) return;
    }
    final auth = context.read<AuthProvider>();
    final family = context.read<FamilyProvider>();
    setState(() => _loggingOut = true);
    await auth.logout();
    family.clear();
    if (!mounted) return;
    if (expired) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your session has expired. Please log in again.'),
        ),
      );
    }
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.welcome, (_) => false);
  }

  /// Take a photo, choose one, or remove the saved one. Kept on this phone.
  Future<void> _changePhoto() async {
    final photos = context.read<ProfilePhotoProvider>();
    final hasPhoto = photos.photo != null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(sheet, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(sheet, 'gallery'),
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Remove photo',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: () => Navigator.pop(sheet, 'remove'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    try {
      if (choice == 'remove') {
        await photos.remove();
        return;
      }
      final file = await sl<ImageService>().pickPhoto(
        fromCamera: choice == 'camera',
      );
      if (file == null || !mounted) return;
      await photos.change(file);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't save the photo. Try again.")),
        );
      }
    }
  }

  /// Asks first. The server has no account-delete API yet, so confirming
  /// only tells the user for now.
  /// Asks first, then deletes the account on the server and clears this
  /// phone. Shows the server's message as a toast, then opens Welcome.
  Future<void> _confirmDeleteAccount() async {
    final ok = await showAppConfirmDialog(
      context,
      title: 'Delete your account?',
      message:
          'Your account, family members, documents and photos will be '
          "removed. This can't be undone.",
      confirmLabel: 'Delete account',
      icon: Icons.no_accounts_outlined,
    );
    if (!ok || !mounted) return;
    setState(() => _deletingAccount = true);
    try {
      final message = await context.read<AuthProvider>().deleteAccount();
      if (!mounted) return;
      final family = context.read<FamilyProvider>();
      family.clear();
      await family.forgetLocalSelf();
      if (!mounted) return;
      try {
        await context.read<ProfilePhotoProvider>().remove();
      } catch (_) {}
      if (!mounted) return;
      showAppToast(context, message);
      await Future<void>.delayed(const Duration(milliseconds: 1800));
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.welcome,
        (_) => false,
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _deletingAccount = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  /// "+919876543210" → "+91 98765 43210"
  static String _formatPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      return '+91 ${digits.substring(2, 7)} ${digits.substring(7)}';
    }
    if (digits.length == 10) {
      return '+91 ${digits.substring(0, 5)} ${digits.substring(5)}';
    }
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final family = context.watch<FamilyProvider>();
    final self = family.self;
    final ownPhoto = context.watch<ProfilePhotoProvider>().photo;
    final phone = auth.user?.mobile;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.screenPadding,
                  AppSizes.lg,
                  AppSizes.screenPadding,
                  // Room for the Ask button over the last item.
                  96,
                ),
                children: [
                  // ── Header: photo, name and phone, like a profile card ──
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _changePhoto,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            if (self != null || ownPhoto != null)
                              MemberAvatar(
                                initials: self?.initials ?? '',
                                color: const CategoryColor(
                                  AppColors.primary,
                                  AppColors.primarySoft,
                                ),
                                photoUrl: ownPhoto == null
                                    ? self?.photoUrl
                                    : null,
                                photoFile: ownPhoto,
                                size: 76,
                                circle: true,
                              )
                            else
                              const _DefaultAvatar(size: 76),
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.surface,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.photo_camera_outlined,
                                  size: 12,
                                  color: AppColors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              self?.fullName ?? 'My profile',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.title.copyWith(fontSize: 22),
                            ),
                            const SizedBox(height: 4),
                            if (phone != null)
                              Text(
                                _formatPhone(phone),
                                style: AppTextStyles.body.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              )
                            else if (auth.isLoadingProfile)
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              )
                            else
                              Text('—', style: AppTextStyles.body),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // ── Two pill buttons, side by side ──
                  Row(
                    children: [
                      if (self != null) ...[
                        Expanded(
                          child: _PillButton(
                            icon: Icons.edit_outlined,
                            label: 'Edit',
                            onTap: () => Navigator.pushNamed(
                              context,
                              AppRoutes.editMember,
                              arguments: self,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: _PillButton(
                          icon: Icons.photo_camera_outlined,
                          label: 'Change photo',
                          onTap: _changePhoto,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // ── Groups ──
                  ProfileMenuGroup(
                    children: [
                      ProfileMenuTile(
                        icon: Icons.person_remove_outlined,
                        title: 'Delete member',
                        subtitle: family.hasLoaded
                            ? '${family.members.length} ${family.members.length == 1 ? 'member' : 'members'} in your family'
                            : 'Remove someone from your family',
                        onTap: () => Navigator.pushNamed(
                          context,
                          AppRoutes.deleteMembers,
                        ),
                      ),
                      ProfileMenuTile(
                        icon: Icons.cloud_upload_outlined,
                        title: 'Cloud storage',
                        subtitle: 'Sync your documents',
                        onTap: () => showCloudStorageSheet(context),
                        trailing: Text(
                          'Free',
                          style: AppTextStyles.small.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ProfileMenuGroup(
                    children: [
                      ProfileMenuTile(
                        icon: Icons.logout_rounded,
                        title: 'Log out',
                        danger: true,
                        loading: _loggingOut,
                        onTap: _loggingOut ? null : () => _logout(),
                      ),
                      ProfileMenuTile(
                        icon: Icons.no_accounts_outlined,
                        title: 'Delete account',
                        subtitle: 'Permanently remove your account',
                        danger: true,
                        loading: _deletingAccount,
                        onTap: _deletingAccount || _loggingOut
                            ? null
                            : _confirmDeleteAccount,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Version stays at the bottom of the screen.
            Padding(
              padding: const EdgeInsets.only(bottom: 12, top: 4),
              child: Text(
                _version == null ? '' : 'Version $_version',
                textAlign: TextAlign.center,
                style: AppTextStyles.caption,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rounded outlined pill with an icon and label, used under the header.
class _PillButton extends StatelessWidget {
  const _PillButton({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      shape: const StadiumBorder(side: BorderSide(color: AppColors.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: AppColors.textPrimary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grey person icon in a circle, shown when there is no profile photo.
class _DefaultAvatar extends StatelessWidget {
  const _DefaultAvatar({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.primarySoft,
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.person_rounded,
        size: size * 0.55,
        color: AppColors.primary.withValues(alpha: 0.6),
      ),
    );
  }
}
