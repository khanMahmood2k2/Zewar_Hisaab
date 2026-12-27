import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../l10n/app_strings.dart';
import '../../services/pocketbase_service.dart';
import '../auth/auth_screen.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _name =
      TextEditingController(text: PocketBaseService.instance.userName);
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  Uint8List? _avatar;
  String? _filename;
  bool _password = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _current, _next, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _choose() async {
    final s = AppStrings.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final choice in ImageSource.values)
          ListTile(
            leading: Icon(choice == ImageSource.camera
                ? Icons.photo_camera_outlined
                : Icons.photo_library_outlined),
            title: Text(
                choice == ImageSource.camera ? s.takePhoto : s.pickFromGallery),
            onTap: () => Navigator.pop(context, choice),
          ),
      ])),
    );
    if (source == null || !mounted) return;
    try {
      final file = await ImagePicker().pickImage(
          source: source, maxWidth: 512, maxHeight: 512, imageQuality: 85);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _avatar = bytes;
        _filename = file.name.isEmpty ? 'avatar.jpg' : file.name;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = s.avatarPickFailed);
    }
  }

  Future<void> _save() async {
    final s = AppStrings.of(context);
    if (_name.text.trim().isEmpty) {
      setState(() => _error = s.missingName);
      return;
    }
    if (_password) {
      if (_current.text.isEmpty) {
        setState(() => _error = s.needPassword);
        return;
      }
      if (_next.text.length < 8) {
        setState(() => _error = s.shortPassword);
        return;
      }
      if (_next.text != _confirm.text) {
        setState(() => _error = s.passwordMismatch);
        return;
      }
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final pb = PocketBaseService.instance;
    try {
      await pb.updateProfile(
          name: _name.text,
          avatar: _avatar,
          filename: _filename,
          oldPassword: _password ? _current.text : null,
          password: _password ? _next.text : null);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(pb.signedIn ? s.profileSaved : s.signInAgain)));
      if (pb.signedIn) {
        Navigator.pop(context);
      } else {
        Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const AuthScreen()),
            (_) => false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = formatPocketBaseError(e, s);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    final avatarUrl = PocketBaseService.instance.userAvatarUrl;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(s.editProfile)),
        body: AbsorbPointer(
            absorbing: _busy,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                    child: InkWell(
                  onTap: _choose,
                  customBorder: const CircleBorder(),
                  child: Stack(children: [
                    CircleAvatar(
                        radius: 54,
                        backgroundColor: scheme.primaryContainer,
                        foregroundImage: _avatar != null
                            ? MemoryImage(_avatar!) as ImageProvider
                            : avatarUrl == null
                                ? null
                                : NetworkImage(avatarUrl.toString()),
                        onForegroundImageError:
                            _avatar != null || avatarUrl != null
                                ? (_, __) {}
                                : null,
                        child: const Icon(Icons.person_outline, size: 48)),
                    PositionedDirectional(
                        end: 0,
                        bottom: 0,
                        child: CircleAvatar(
                            radius: 18,
                            backgroundColor: scheme.primary,
                            child: Icon(Icons.photo_camera_outlined,
                                color: scheme.onPrimary, size: 20))),
                  ]),
                )),
                TextButton(onPressed: _choose, child: Text(s.changeAvatar)),
                const SizedBox(height: 12),
                TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 255,
                    decoration: InputDecoration(
                        labelText: s.fullName,
                        prefixIcon: const Icon(Icons.person_outline))),
                Card(
                    child: SwitchListTile(
                  title: Text(s.changePassword),
                  secondary: const Icon(Icons.lock_outline),
                  value: _password,
                  onChanged: (v) => setState(() {
                    _password = v;
                    _error = null;
                    _current.clear();
                    _next.clear();
                    _confirm.clear();
                  }),
                )),
                if (_password)
                  for (final field in [
                    (_current, s.currentPassword),
                    (_next, s.newPassword),
                    (_confirm, s.confirmPassword)
                  ])
                    Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TextField(
                            controller: field.$1,
                            obscureText: true,
                            enableSuggestions: false,
                            autocorrect: false,
                            autofillHints: [
                              field.$1 == _current
                                  ? AutofillHints.password
                                  : AutofillHints.newPassword
                            ],
                            decoration: InputDecoration(
                                labelText: field.$2,
                                helperText: field.$1 == _next
                                    ? s.passwordHint
                                    : null))),
                if (_error != null)
                  Text(_error!, style: TextStyle(color: scheme.error)),
                const SizedBox(height: 16),
                FilledButton.icon(
                    onPressed: _busy ? null : _save,
                    icon: const Icon(Icons.check),
                    label: Text(s.saveChanges)),
                if (_busy) const LinearProgressIndicator(),
              ],
            )),
      ),
    );
  }
}
