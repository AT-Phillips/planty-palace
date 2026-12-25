import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../services/auth_service.dart';
import '../services/photo_storage_service.dart';
import '../services/plant_store.dart';
import '../styles/app_theme.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/foliage.dart';
import '../widgets/top_bar.dart';
import '../widgets/inset_group.dart';
import '../widgets/password_field.dart';
import '../widgets/photo_picker.dart';
import '../widgets/primitives.dart';
import '../widgets/profile_avatar.dart';
import 'main_shell.dart';
import '../styles/thicket_icons.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isUploadingPhoto = false;
  bool _isSubmitting = false;
  String? _error;

  /// Whether the guest form signs in to an existing account rather than
  /// making one.
  bool _signingIn = false;

  @override
  void initState() {
    super.initState();
    _nameController.text = AuthService.instance.displayName ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // --- Photo / avatar -------------------------------------------------------

  Future<void> _saveName() async {
    FocusScope.of(context).unfocus();
    try {
      await AuthService.instance.updateProfile(
        displayName: _nameController.text.trim(),
      );
      if (!mounted) return;
      setState(() {});
      showAppSnack(context, 'Name updated');
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, authErrorMessage(e), error: true);
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final picked = await pickPhoto(context, source);
    if (picked == null || !mounted) return;

    setState(() => _isUploadingPhoto = true);
    try {
      final uid = AuthService.instance.currentUser!.uid;
      final photoUrl = await PhotoStorageService().uploadProfilePhoto(
        uid,
        picked,
      );
      await AuthService.instance.updateProfile(photoUrl: photoUrl);
      if (!mounted) return;
      setState(() {});
    } catch (e) {
      debugPrint('Profile photo upload failed: $e');
      if (!mounted) return;
      showAppSnack(
        context,
        "Couldn't update your photo. Check your connection and try again.",
        error: true,
      );
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _selectPreset(int index) async {
    try {
      await AuthService.instance.updateProfile(
        photoUrl: presetAvatarValue(index),
      );
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) showAppSnack(context, authErrorMessage(e), error: true);
    }
  }

  // --- Account --------------------------------------------------------------

  /// Validates locally before spending a network round trip, so the common
  /// mistakes (empty field, obvious typo, short password) are caught
  /// instantly instead of coming back as a Firebase error code.
  String? _validateCredentials() {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty) return 'Enter an email address.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'That email address does not look right.';
    }
    if (password.length < 6) {
      return _signingIn
          ? 'Enter your password.'
          : 'Pick a password at least 6 characters long.';
    }
    return null;
  }

  Future<void> _signIn() async {
    FocusScope.of(context).unfocus();
    final validationError = _validateCredentials();
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }

    final here = PlantStore.instance.plants.length;
    if (here > 0) {
      final confirmed = await showAppConfirm(
        context,
        title: 'Leave these plants behind?',
        message:
            '${here == 1 ? 'The plant' : 'The $here plants'} on this phone '
            "${here == 1 ? "isn't" : "aren't"} in an account, and can't be "
            'brought back once you sign in to another one.',
        confirmLabel: 'Sign in anyway',
        destructive: true,
      );
      if (!confirmed || !mounted) return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await AuthService.instance.signInExisting(
        _emailController.text.trim(),
        _passwordController.text,
      );
      TextInput.finishAutofillContext();
      if (mounted) MainShell.of(context)?.restart();
    } catch (e) {
      debugPrint('Sign in failed: $e');
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = authErrorMessage(e);
      });
    }
  }

  Future<void> _forgotPassword() async {
    final email = await showAppPrompt(
      context,
      title: 'Reset your password',
      hintText: 'Email',
      initialValue: _emailController.text.trim(),
      confirmLabel: 'Send reset link',
    );
    if (email == null) return;
    try {
      await AuthService.instance.sendPasswordReset(email);
      if (mounted) {
        showAppSnack(
          context,
          'If $email has an account, a reset link is on its way.',
        );
      }
    } catch (e) {
      debugPrint('Password reset failed: $e');
      if (mounted) showAppSnack(context, authErrorMessage(e), error: true);
    }
  }

  Future<void> _upgrade() async {
    FocusScope.of(context).unfocus();
    final validationError = _validateCredentials();
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await AuthService.instance.upgradeToEmailAccount(
        _emailController.text.trim(),
        _passwordController.text,
      );
      TextInput.finishAutofillContext();
      if (!mounted) return;
      setState(() {});
      showAppSnack(context, 'Account saved. Your plants are backed up.');
    } catch (e) {
      debugPrint('Account upgrade failed: $e');
      if (!mounted) return;
      setState(() => _error = authErrorMessage(e));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _signOut() async {
    final confirmed = await showAppConfirm(
      context,
      title: 'Sign out?',
      message:
          'You can sign back in anytime with your email and password to get '
          'your plants back.',
      confirmLabel: 'Sign out',
    );
    if (!confirmed) return;
    try {
      await AuthService.instance.signOut();
    } catch (e) {
      debugPrint('Sign out failed: $e');
    }
    if (mounted) MainShell.of(context)?.restart();
  }

  Future<void> _changePassword() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) => const _ChangePasswordDialog(),
    );
    if (changed == true && mounted) {
      showAppSnack(context, 'Password updated');
    }
  }

  Future<void> _deleteAccount() async {
    final isEmailAccount =
        !AuthService.instance.isAnonymous && AuthService.instance.email != null;

    // Deleting an account is irreversible and wipes every plant, so it takes
    // two deliberate steps: confirm the consequence, then (for a real
    // account) re-enter the password.
    final confirmed = await showAppConfirm(
      context,
      title: isEmailAccount ? 'Delete account?' : 'Delete everything?',
      message:
          'This permanently deletes every space, plant, cutting and photo '
          '${isEmailAccount ? 'tied to this account' : 'you have added'}. '
          'It cannot be undone.',
      confirmLabel: 'Delete everything',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    String? password;
    if (isEmailAccount) {
      password = await showAppPrompt(
        context,
        title: 'Confirm your password',
        hintText: 'Password',
        obscureText: true,
        confirmLabel: 'Delete account',
        destructive: true,
      );
      if (password == null || !mounted) return;
    }

    setState(() => _isSubmitting = true);
    try {
      await AuthService.instance.deleteAccount(currentPassword: password);
      if (mounted) MainShell.of(context)?.restart();
    } catch (e) {
      debugPrint('Account deletion failed: $e');
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = authErrorMessage(e);
      });
    }
  }

  // --- Sections -------------------------------------------------------------

  /// The picture, name and email on the canopy, like the top of Today.
  Widget _header() {
    final p = context.palette;
    return CanopyPanel(
      borderRadius: AppRadius.leaf(200),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
      child: Row(
        children: [
          Semantics(
            container: true,
            excludeSemantics: true,
            button: true,
            label: 'Change picture',
            onTap: _isUploadingPhoto ? null : _changePicture,
            child: GestureDetector(
              onTap: _isUploadingPhoto ? null : _changePicture,
              child: SizedBox(
                width: 88,
                height: 88,
                child:
                    _isUploadingPhoto
                        ? const Center(
                          child: CircularProgressIndicator.adaptive(),
                        )
                        : Stack(
                          clipBehavior: Clip.none,
                          children: [
                            ProfileAvatar(
                              photoUrl: AuthService.instance.photoUrl,
                              size: 88,
                            ),
                            Positioned(
                              right: -4,
                              bottom: -4,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: p.onCanopy,
                                  borderRadius: AppRadius.leaf(32),
                                ),
                                child: Icon(
                                  ThicketIcons.camera,
                                  size: 18,
                                  color: p.canopy,
                                ),
                              ),
                            ),
                          ],
                        ),
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AuthService.instance.displayName?.isNotEmpty == true
                      ? AuthService.instance.displayName!
                      : 'Guest',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.plantNameStyle(
                    context,
                    size: 24,
                  ).copyWith(color: p.onCanopy),
                ),
                const SizedBox(height: 3),
                Text(
                  AuthService.instance.isAnonymous
                      ? 'Not backed up yet'
                      : AuthService.instance.email ?? 'Signed in',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: p.onCanopy.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Take one, choose one, or use one of the drawn pictures.
  Future<void> _changePicture() async {
    final chosen = await showAppSheet<Object>(
      context,
      builder: (context) {
        final current = presetAvatarIndex(AuthService.instance.photoUrl);
        return Padding(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 4, Gap.screen, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Your picture',
                style: AppTheme.plantNameStyle(context, size: 22),
              ),
              Gap.lg,
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < presetAvatarIcons.length; i++)
                    GestureDetector(
                      onTap: () => Navigator.pop(context, i),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color:
                                current == i
                                    ? context.palette.fern
                                    : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: ProfileAvatar(
                          photoUrl: presetAvatarValue(i),
                          size: 46,
                        ),
                      ),
                    ),
                ],
              ),
              Gap.lg,
              Row(
                children: [
                  for (final (source, icon, label) in [
                    (ImageSource.camera, ThicketIcons.camera, 'Take photo'),
                    (ImageSource.gallery, ThicketIcons.gallery, 'Choose photo'),
                  ]) ...[
                    if (source == ImageSource.gallery)
                      const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: Icon(icon, size: 18),
                        label: Text(label, textAlign: TextAlign.center),
                        onPressed: () => Navigator.pop(context, source),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
    if (!mounted) return;
    if (chosen is int) await _selectPreset(chosen);
    if (chosen is ImageSource) await _pickPhoto(chosen);
  }

  Widget _nameSection() {
    return TextField(
      controller: _nameController,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _saveName(),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: 'Your name',
        suffixIcon:
            _nameController.text.trim() ==
                    (AuthService.instance.displayName ?? '')
                ? null
                : Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: TextButton(
                    onPressed: _saveName,
                    child: const Text('Save'),
                  ),
                ),
      ),
    );
  }

  Widget _anonymousSection() {
    final p = context.palette;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _signingIn ? 'Sign in' : 'Back up your plants',
            style: AppTheme.plantNameStyle(context, size: 22),
          ),
          const SizedBox(height: 6),
          Text(
            _signingIn
                ? 'Get back the plants you saved with your email.'
                : 'Add an email and password so you can get your plants back '
                    'on a new phone, or after reinstalling.',
            style: TextStyle(fontSize: 13.5, height: 1.5, color: p.inkSoft),
          ),
          Gap.lg,
          AutofillGroup(
            // Offered to the phone's password manager only once it worked.
            onDisposeAction: AutofillContextAction.cancel,
            child: Column(
              children: [
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [
                    AutofillHints.username,
                    AutofillHints.email,
                  ],
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 12),
                PasswordField(
                  controller: _passwordController,
                  label: 'Password',
                  isNew: !_signingIn,
                  onSubmitted: _signingIn ? _signIn : _upgrade,
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            _ErrorLine(message: _error!),
          ],
          Gap.md,
          FilledButton(
            onPressed:
                _isSubmitting
                    ? null
                    : _signingIn
                    ? _signIn
                    : _upgrade,
            child:
                _isSubmitting
                    ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                    )
                    : Text(_signingIn ? 'Sign in' : 'Create account'),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed:
                _isSubmitting
                    ? null
                    : () => setState(() {
                      _signingIn = !_signingIn;
                      _error = null;
                    }),
            child: Text(
              _signingIn ? 'Create an account instead' : 'I already have one',
            ),
          ),
          if (_signingIn)
            TextButton(
              onPressed: _isSubmitting ? null : _forgotPassword,
              child: const Text('Forgot password?'),
            ),
        ],
      ),
    );
  }

  Widget _deleteRow(String title) {
    final red = Theme.of(context).colorScheme.error;
    return InsetGroup(
      margin: EdgeInsets.zero,
      children: [
        InsetRow(
          icon: ThicketIcons.trash,
          iconColor: red,
          title: title,
          titleColor: red,
          showChevron: false,
          onTap: _isSubmitting ? null : _deleteAccount,
        ),
      ],
    );
  }

  Widget _accountManagementSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InsetGroup(
          header: 'Account',
          dividerIndent: 56,
          margin: EdgeInsets.zero,
          children: [
            if (AuthService.instance.email != null)
              InsetRow(
                icon: Icons.lock_outline,
                title: 'Change password',
                onTap: _changePassword,
              ),
            InsetRow(
              icon: Icons.logout,
              title: 'Sign out',
              onTap: _signOut,
              showChevron: false,
            ),
          ],
        ),
        Gap.md,
        _deleteRow('Delete account'),
        if (_error != null) ...[Gap.md, _ErrorLine(message: _error!)],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAnonymous = AuthService.instance.isAnonymous;

    return Scaffold(
      appBar: const TopBar(title: 'Profile'),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          Gap.screen,
          16,
          Gap.screen,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _header(),
          Gap.lg,
          _nameSection(),
          Gap.lg,
          if (isAnonymous) _anonymousSection() else _accountManagementSection(),
          if (isAnonymous && !_signingIn) ...[
            const SizedBox(height: 28),
            _deleteRow('Delete all my data'),
          ],
        ],
      ),
    );
  }
}

/// An inline form error, on a soft error-tinted panel rather than as bare red
/// text - so it reads as part of the form instead of a stray sentence.
class _ErrorLine extends StatelessWidget {
  final String message;

  const _ErrorLine({required this.message});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: p.coralSoft,
        borderRadius: AppRadius.smAll,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, size: 16, color: scheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12.5, height: 1.4, color: p.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// The change-password form.
///
/// A real widget rather than an inline `StatefulBuilder` inside `showDialog`,
/// so its two [TextEditingController]s are disposed when the dialog closes -
/// the previous inline version leaked one pair per invocation.
class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_newController.text.length < 6) {
      setState(() => _error = 'Pick a password at least 6 characters long.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await AuthService.instance.changePassword(
        _currentController.text,
        _newController.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Password change failed: $e');
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = authErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Container(
        decoration: BoxDecoration(
          color: p.cardRaised,
          borderRadius: AppRadius.xlAll,
          boxShadow: p.shadowHi,
        ),
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Change password',
              textAlign: TextAlign.center,
              style: AppTheme.plantNameStyle(context, size: 20),
            ),
            Gap.md,
            PasswordField(
              controller: _currentController,
              label: 'Current password',
              autofocus: true,
              action: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            PasswordField(
              controller: _newController,
              label: 'New password',
              isNew: true,
              onSubmitted: _submit,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              _ErrorLine(message: _error!),
            ],
            Gap.lg,
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child:
                  _submitting
                      ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator.adaptive(
                          strokeWidth: 2,
                        ),
                      )
                      : const Text('Save'),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('Cancel', style: TextStyle(color: p.inkSoft)),
            ),
          ],
        ),
      ),
    );
  }
}
