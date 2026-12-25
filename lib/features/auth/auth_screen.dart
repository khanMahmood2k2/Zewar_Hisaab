import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocketbase/pocketbase.dart';
import '../../data/bill_repository.dart';
import '../../l10n/app_strings.dart';
import '../../services/locale_service.dart';
import '../../services/pocketbase_service.dart';
import '../../services/theme_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/brand_logo.dart';
import '../home/home_screen.dart';

/// Shared helper to format PocketBase errors into readable messages.
String formatPocketBaseError(Object e, AppStrings s) {
  if (e is ClientException) {
    if (e.statusCode == 0) {
      return kDebugMode
          ? s.connectionErrorMsg(PocketBaseService.instance.serverUrl)
          : s.releaseConnectionErrorMsg;
    }
    final data = e.response['data'];
    if (data is Map && data.isNotEmpty) {
      final details = data.entries.map((entry) {
        final val = entry.value;
        if (val is Map && val['message'] != null) {
          return '${entry.key}: ${val['message']}';
        }
        return '${entry.key}: $val';
      }).join('\n');
      if (details.isNotEmpty) return details;
    }
    final msg = e.response['message']?.toString();
    if (msg != null && msg.isNotEmpty) return msg;
  }
  return kDebugMode
      ? s.connectionErrorMsg(PocketBaseService.instance.serverUrl)
      : s.releaseConnectionErrorMsg;
}

/// Shared dialog allowing users to point the app to their PocketBase server.
Future<void> showPocketBaseServerDialog(BuildContext context) async {
  final s = AppStrings.of(context);
  final controller =
      TextEditingController(text: PocketBaseService.instance.serverUrl);

  final newUrl = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.serverSettingsTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                hintText: s.serverUrlHint,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 6, children: [
              ActionChip(
                label: const Text('127.0.0.1:8090 (ADB)'),
                onPressed: () => controller.text = 'http://127.0.0.1:8090',
              ),
              ActionChip(
                label: const Text('10.0.2.2:8090 (Emulator)'),
                onPressed: () => controller.text = 'http://10.0.2.2:8090',
              ),
            ]),
            const SizedBox(height: 10),
            Text(
              s.serverUrlHelper,
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: Text(s.saveAndTest),
        ),
      ],
    ),
  );
  controller.dispose();
  if (newUrl == null || newUrl.isEmpty) return;

  await PocketBaseService.instance.setServerUrl(newUrl);
  final ok = await PocketBaseService.instance.checkHealth();
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        ok
            ? s.serverConnectedMsg(PocketBaseService.instance.serverUrl)
            : s.serverUnreachableMsg(PocketBaseService.instance.serverUrl),
      ),
    ),
  );
}

/// Dedicated Sign-In and Create-Account screen shown when the user is logged out.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.initialSignUp = false});

  final bool initialSignUp;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _picker = ImagePicker();

  Uint8List? _avatarBytes;
  String? _avatarFilename;

  late bool _isSignUp = widget.initialSignUp;
  bool _obscurePassword = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar(ImageSource source) async {
    final s = AppStrings.of(context);
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _avatarBytes = bytes;
        _avatarFilename = file.name.isNotEmpty ? file.name : 'avatar.jpg';
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = s.avatarPickFailed);
    }
  }

  Future<void> _showAvatarSourceSheet() async {
    final s = AppStrings.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(s.pickFromGallery),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: Text(s.takePhoto),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source != null) {
      await _pickAvatar(source);
    }
  }

  void _enterHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      (_) => false,
    );
  }

  Future<void> _submit() async {
    final s = AppStrings.of(context);
    final name = _name.text.trim();
    final email = _email.text.trim();
    final password = _password.text;

    if (_isSignUp) {
      if (name.isEmpty) {
        setState(() => _error = s.missingName);
        return;
      }
      if (_avatarBytes == null || _avatarBytes!.isEmpty) {
        setState(() => _error = s.missingAvatar);
        return;
      }
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = s.invalidEmail);
      return;
    }
    if (password.length < 8) {
      setState(() => _error = s.shortPassword);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (_isSignUp) {
        await PocketBaseService.instance.signUp(
          name: name,
          email: email,
          password: password,
          avatarBytes: _avatarBytes!,
          avatarFilename: _avatarFilename ?? 'avatar.jpg',
        );
      } else {
        await PocketBaseService.instance.signIn(email, password);
      }

      // Best-effort initial sync after login; never block navigation if it fails.
      try {
        await PocketBaseService.instance.syncBills(BillRepository());
      } catch (_) {}

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isSignUp ? s.accountCreatedMsg : s.signedInMsg),
        ),
      );
      _enterHome();
    } catch (e) {
      if (mounted) setState(() => _error = formatPocketBaseError(e, s));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: AppColors.brandGradient,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(28),
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          if (kDebugMode)
                            IconButton(
                              tooltip: s.serverSettingsTitle,
                              color: Colors.white,
                              onPressed: () =>
                                  showPocketBaseServerDialog(context),
                              icon: const Icon(Icons.dns_outlined),
                            ),
                          const Spacer(),
                          IconButton(
                            tooltip: s.themeToggleTooltip,
                            color: Colors.white,
                            onPressed: () => ThemeService.instance
                                .toggleFromBrightness(theme.brightness),
                            icon: Icon(
                              theme.brightness == Brightness.dark
                                  ? Icons.light_mode_outlined
                                  : Icons.dark_mode_outlined,
                            ),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => LocaleService.instance.toggle(),
                            icon: const Icon(Icons.translate, size: 18),
                            label: Text(s.languageToggleLabel),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const BrandLogo(size: 76),
                      const SizedBox(height: 12),
                      Text(
                        s.appTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isSignUp ? s.signupSubtitle : s.loginSubtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.goldLight.withValues(alpha: 0.92),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment<bool>(
                        value: false,
                        icon: const Icon(Icons.login, size: 18),
                        label: Text(s.signIn),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        icon: const Icon(Icons.person_add_outlined, size: 18),
                        label: Text(s.createAccount),
                      ),
                    ],
                    selected: {_isSignUp},
                    onSelectionChanged: _busy
                        ? null
                        : (selection) => setState(() {
                              _isSignUp = selection.first;
                              _error = null;
                            }),
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_isSignUp) ...[
                            Center(
                              child: Column(
                                children: [
                                  InkWell(
                                    onTap: _busy
                                        ? null
                                        : _showAvatarSourceSheet,
                                    borderRadius: BorderRadius.circular(48),
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: AppColors.goldGradient,
                                      ),
                                      child: CircleAvatar(
                                        radius: 40,
                                        backgroundColor:
                                            scheme.surfaceContainerHigh,
                                        backgroundImage: _avatarBytes != null
                                            ? MemoryImage(_avatarBytes!)
                                            : null,
                                        child: _avatarBytes == null
                                            ? Icon(
                                                Icons.add_a_photo_outlined,
                                                size: 28,
                                                color: scheme.primary,
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  TextButton.icon(
                                    onPressed: _busy
                                        ? null
                                        : _showAvatarSourceSheet,
                                    icon: const Icon(
                                      Icons.photo_camera_outlined,
                                      size: 18,
                                    ),
                                    label: Text(
                                      _avatarBytes == null
                                          ? s.chooseAvatar
                                          : s.changeAvatar,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _name,
                              textCapitalization: TextCapitalization.words,
                              autofillHints: const [AutofillHints.name],
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                labelText: s.fullName,
                                prefixIcon: const Icon(Icons.person_outline),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: s.email,
                              prefixIcon: const Icon(Icons.email_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _password,
                            obscureText: _obscurePassword,
                            autofillHints: const [AutofillHints.password],
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              labelText: s.passwordHint,
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            onSubmitted: (_) => _submit(),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color:
                                    scheme.error.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color:
                                      scheme.error.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.error_outline,
                                    size: 18,
                                    color: scheme.error,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _error!,
                                      style: TextStyle(
                                        color: scheme.error,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    _isSignUp ? s.createAccount : s.signIn,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _enterHome,
                    icon: const Icon(Icons.offline_bolt_outlined),
                    label: Text(s.continueAsGuest),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
