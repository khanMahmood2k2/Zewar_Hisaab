import 'package:pocketbase/pocketbase.dart' show ClientException;
import 'package:material_ui/material_ui.dart';
import '../../l10n/app_strings.dart';
import '../../services/chat_service.dart';
import '../../services/pocketbase_service.dart';
import '../auth/auth_screen.dart';

class _ChatMessage {
  _ChatMessage({
    required this.user,
    required this.text,
    this.question = '',
  });

  final bool user;
  final String text;
  final String question;
  bool reported = false;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _service = ChatService();
  final List<_ChatMessage> _messages = [];
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Strips basic Markdown tokens if the model ever returns them.
  String _cleanText(String raw) {
    return raw
        .replaceAll('**', '')
        .replaceAll(RegExp(r'^\s*\*\s+', multiLine: true), '• ')
        .replaceAll(RegExp(r'^#{1,3}\s+', multiLine: true), '')
        .trim();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send([String? preset]) async {
    final s = AppStrings.of(context);
    final q = (preset ?? _input.text).trim();
    if (q.isEmpty || !PocketBaseService.instance.signedIn || _busy) return;
    if (preset == null) _input.clear();

    // Send up to the last 3 completed exchanges as context for follow-ups.
    final history = _messages
        .skip(_messages.length > 6 ? _messages.length - 6 : 0)
        .map((m) => {
              'role': m.user ? 'user' : 'model',
              'text': m.text,
            })
        .toList();

    setState(() {
      _messages.add(_ChatMessage(user: true, text: q));
      _busy = true;
    });
    _scrollToBottom();

    String a;
    try {
      a = _cleanText(await _service.ask(q, history: history));
      if (a.isEmpty) throw const FormatException('Empty answer');
    } catch (error) {
      if (!mounted) return;
      final status = error is ClientException ? error.statusCode : 0;
      if (status == 401) PocketBaseService.instance.signOut();
      final message = switch (status) {
        401 || 403 => s.chatSignInRequired,
        429 => s.isUrdu
            ? 'کچھ دیر بعد دوبارہ کوشش کریں۔'
            : 'Too many requests. Please try again later.',
        400 || 422 => s.isUrdu
            ? 'سوال مختصر یا تبدیل کر کے دوبارہ پوچھیں۔'
            : 'Try shortening or rephrasing the question.',
        _ => s.chatReachError,
      };
      setState(() {
        _messages.removeLast();
        _busy = false;
        if (_input.text.isEmpty) _input.text = q;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    if (mounted) {
      setState(() {
        _messages.add(_ChatMessage(user: false, text: a, question: q));
        _busy = false;
      });
      _scrollToBottom();
    }
  }

  Future<void> _openReportDialog(_ChatMessage message) async {
    final s = AppStrings.of(context);
    final reasons = s.reportReasons;
    String selected = reasons.first;
    final noteController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(s.reportDialogTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.reportDialogPrompt),
                const SizedBox(height: 8),
                RadioGroup<String>(
                  groupValue: selected,
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selected = v);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final reason in reasons)
                        RadioListTile<String>(
                          value: reason,
                          title: Text(reason),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: noteController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: s.detailsOptional,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.submitReport),
            ),
          ],
        ),
      ),
    );

    final note = noteController.text.trim();
    noteController.dispose();
    if (confirmed != true) return;

    final sent = await _service.reportAnswer(
      question: message.question,
      answer: message.text,
      reason: selected,
      note: note,
    );
    if (!mounted) return;
    setState(() => message.reported = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(sent ? s.reportSubmitted : s.reportSavedLocally),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    final signedIn = PocketBaseService.instance.signedIn;

    return Scaffold(
      appBar: AppBar(title: Text(s.assistantTitle)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            s.aiDisclaimer,
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
        if (!signedIn)
          MaterialBanner(
            content: Text(s.signInForChatBanner),
            actions: [
              TextButton(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AuthScreen(),
                    ),
                  );
                  if (mounted) setState(() {});
                },
                child: Text(s.signIn),
              ),
            ],
          ),
        Expanded(
          child: _messages.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const SizedBox(height: 16),
                    Icon(
                      Icons.auto_awesome_outlined,
                      size: 40,
                      color: scheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      s.chatEmptyPrompt,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final suggestion in s.chatSuggestions)
                          ActionChip(
                            label: Text(suggestion),
                            onPressed: !signedIn || _busy
                                ? null
                                : () => _send(suggestion),
                          ),
                      ],
                    ),
                  ],
                )
              : ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.all(12),
                  children: [
                    for (final m in _messages)
                      Align(
                        alignment: m.user
                            ? AlignmentDirectional.centerEnd
                            : AlignmentDirectional.centerStart,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * 0.84,
                          ),
                          child: Card(
                            color: m.user
                                ? scheme.primary
                                : scheme.surfaceContainerLow,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SelectableText(
                                    m.text,
                                    style: TextStyle(
                                      color: m.user
                                          ? scheme.onPrimary
                                          : scheme.onSurface,
                                    ),
                                  ),
                                  if (!m.user) ...[
                                    const SizedBox(height: 4),
                                    Align(
                                      alignment: AlignmentDirectional.centerEnd,
                                      child: TextButton.icon(
                                        onPressed: m.reported
                                            ? null
                                            : () => _openReportDialog(m),
                                        icon: Icon(
                                          m.reported
                                              ? Icons.flag
                                              : Icons.flag_outlined,
                                          size: 16,
                                        ),
                                        label: Text(
                                          m.reported ? s.reported : s.report,
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_busy)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  enabled: signedIn,
                  maxLength: 500,
                  textInputAction: TextInputAction.send,
                  decoration: InputDecoration(
                    counterText: "",
                    hintText: s.chatHint,
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                onPressed: !signedIn || _busy ? null : () => _send(),
                icon: const Icon(Icons.send),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
