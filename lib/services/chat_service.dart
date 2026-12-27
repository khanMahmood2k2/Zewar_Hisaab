import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'pocketbase_service.dart';

/// Sends questions and answer reports to the PocketBase hooks in pb_hooks/chat.pb.js.
/// The Gemini API key stays on the server and is never inside the app.
class ChatService {
  static const _localReportsKey = 'chat_reports_queue';

  Future<String> ask(
    String question, {
    List<Map<String, String>> history = const [],
  }) async {
    final res = await PocketBaseService.instance.pb.send(
      '/api/chat',
      method: 'POST',
      body: {
        'question': question,
        if (history.isNotEmpty) 'history': history,
      },
    ).timeout(const Duration(seconds: 28));
    final answer = res['answer'];
    if (answer is! String || answer.trim().isEmpty) {
      throw const FormatException('Missing chat answer');
    }
    return answer.trim();
  }

  /// Reports an inaccurate or unsafe AI response to PocketBase, falling back to
  /// local storage if the server cannot be reached. Returns true if sent to server.
  Future<bool> reportAnswer({
    required String question,
    required String answer,
    required String reason,
    String note = '',
  }) async {
    final payload = {
      'question': question,
      'answer': answer,
      'reason': reason,
      'note': note,
      'reportedAt': DateTime.now().toIso8601String(),
    };

    try {
      final result = await PocketBaseService.instance.pb
          .send(
            '/api/chat/report',
            method: 'POST',
            body: payload,
          )
          .timeout(const Duration(seconds: 10));
      if (result['ok'] != true) throw const FormatException('Report failed');
      return true;
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_localReportsKey);
      final list = raw == null
          ? <Map<String, dynamic>>[]
          : (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      list.add(payload);
      await prefs.setString(_localReportsKey, jsonEncode(list));
      return false;
    }
  }
}
