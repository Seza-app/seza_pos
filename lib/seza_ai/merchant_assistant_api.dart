import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:seza_pos/seza_ai/ai_language.dart';

class MerchantAssistantReply {
  final String answer;
  final String language;
  final Map<String, dynamic> salesSummary;
  final String? responseId;
  final Map<String, dynamic>? structured;

  const MerchantAssistantReply({
    required this.answer,
    required this.language,
    required this.salesSummary,
    this.responseId,
    this.structured,
  });

  factory MerchantAssistantReply.fromJson(Map<String, dynamic> json) {
    return MerchantAssistantReply(
      answer: (json['answer'] ?? '').toString(),
      language: (json['data']?['language'] ?? '').toString(),
      salesSummary: (json['data']?['salesSummary'] as Map?)
              ?.cast<String, dynamic>() ??
          const <String, dynamic>{},
      responseId: (json['responseId'] ?? '').toString().trim().isEmpty
          ? null
          : (json['responseId'] ?? '').toString(),
      structured: (json['structured'] as Map?)?.cast<String, dynamic>(),
    );
  }
}

class MerchantDailySummaryReply {
  final String summary;
  final List<String> highlights;
  final List<String> actions;
  final String? responseId;

  const MerchantDailySummaryReply({
    required this.summary,
    required this.highlights,
    required this.actions,
    this.responseId,
  });

  factory MerchantDailySummaryReply.fromJson(Map<String, dynamic> json) {
    final payload = (json['summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    return MerchantDailySummaryReply(
      summary: (payload['summary'] ?? '').toString(),
      highlights: (payload['highlights'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(),
      actions: (payload['actions'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(),
      responseId: (json['responseId'] ?? '').toString().trim().isEmpty
          ? null
          : (json['responseId'] ?? '').toString(),
    );
  }
}

class MerchantExplainReply {
  final String explanation;
  final String status;
  final List<String> nextSteps;
  final String? responseId;

  const MerchantExplainReply({
    required this.explanation,
    required this.status,
    required this.nextSteps,
    this.responseId,
  });

  factory MerchantExplainReply.fromJson(Map<String, dynamic> json) {
    final payload = (json['explanation'] as Map?)?.cast<String, dynamic>() ?? const {};
    return MerchantExplainReply(
      explanation: (payload['explanation'] ?? '').toString(),
      status: (payload['status'] ?? '').toString(),
      nextSteps: (payload['nextSteps'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(),
      responseId: (json['responseId'] ?? '').toString().trim().isEmpty
          ? null
          : (json['responseId'] ?? '').toString(),
    );
  }
}

class MerchantSuggestionsReply {
  final List<String> suggestions;
  final List<String> risks;
  final String? responseId;

  const MerchantSuggestionsReply({
    required this.suggestions,
    required this.risks,
    this.responseId,
  });

  factory MerchantSuggestionsReply.fromJson(Map<String, dynamic> json) {
    return MerchantSuggestionsReply(
      suggestions: (json['suggestions'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(),
      risks: (json['risks'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(),
      responseId: (json['responseId'] ?? '').toString().trim().isEmpty
          ? null
          : (json['responseId'] ?? '').toString(),
    );
  }
}

class MerchantSupportReply {
  final String reply;
  final String? responseId;

  const MerchantSupportReply({required this.reply, this.responseId});

  factory MerchantSupportReply.fromJson(Map<String, dynamic> json) {
    return MerchantSupportReply(
      reply: (json['reply'] ?? '').toString(),
      responseId: (json['responseId'] ?? '').toString().trim().isEmpty
          ? null
          : (json['responseId'] ?? '').toString(),
    );
  }
}

class MerchantVoiceCommandReply {
  final String intent;
  final String response;
  final Map<String, String> slots;
  final String? responseId;

  const MerchantVoiceCommandReply({
    required this.intent,
    required this.response,
    required this.slots,
    this.responseId,
  });

  factory MerchantVoiceCommandReply.fromJson(Map<String, dynamic> json) {
    final rawSlots = (json['slots'] as Map?)?.cast<String, dynamic>() ?? const {};
    return MerchantVoiceCommandReply(
      intent: (json['intent'] ?? '').toString(),
      response: (json['response'] ?? '').toString(),
      slots: rawSlots.map((key, value) => MapEntry(key, value.toString())),
      responseId: (json['responseId'] ?? '').toString().trim().isEmpty
          ? null
          : (json['responseId'] ?? '').toString(),
    );
  }
}

class MerchantAssistantApi {
  MerchantAssistantApi({http.Client? client}) : _client = client ?? http.Client();

  static const String _baseUrl = String.fromEnvironment(
    'SEZA_AI_ASSISTANT_BASE',
    defaultValue: 'http://localhost:8787',
  );
  static const String _path = String.fromEnvironment(
    'SEZA_AI_ASSISTANT_PATH',
    defaultValue: '/ai/merchant-assistant',
  );
  static const String _dailySummaryPath = String.fromEnvironment(
    'SEZA_AI_DAILY_SUMMARY_PATH',
    defaultValue: '/ai/daily-summary',
  );
  static const String _explainPath = String.fromEnvironment(
    'SEZA_AI_EXPLAIN_PATH',
    defaultValue: '/ai/explain-transaction',
  );
  static const String _suggestPath = String.fromEnvironment(
    'SEZA_AI_SUGGEST_PATH',
    defaultValue: '/ai/smart-suggestions',
  );
  static const String _supportPath = String.fromEnvironment(
    'SEZA_AI_SUPPORT_PATH',
    defaultValue: '/ai/support-reply',
  );
  static const String _voicePath = String.fromEnvironment(
    'SEZA_AI_VOICE_PATH',
    defaultValue: '/ai/voice-command',
  );

  final http.Client _client;

  void dispose() {
    _client.close();
  }

  Future<MerchantAssistantReply> ask({
    required String question,
    required String resellerId,
    String? merchantId,
    String? previousResponseId,
    SezaAiLanguage language = SezaAiLanguage.fr,
  }) async {
    final uri = Uri.parse(_baseUrl).resolve(_path);
    final payload = <String, dynamic>{
      'question': question,
      'resellerId': resellerId,
      'merchantId': merchantId,
      'language': language.code,
    };
    if (previousResponseId != null &&
        previousResponseId.trim().isNotEmpty) {
      payload['previousResponseId'] = previousResponseId.trim();
    }
    final response = await _client
        .post(
          uri,
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('AI assistant failed: HTTP ${response.statusCode}.');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('AI assistant returned invalid JSON.');
    }

    return MerchantAssistantReply.fromJson(decoded);
  }

  Future<MerchantDailySummaryReply> dailySummary({
    required String resellerId,
    SezaAiLanguage language = SezaAiLanguage.fr,
  }) async {
    final uri = Uri.parse(_baseUrl).resolve(_dailySummaryPath);
    final response = await _client
        .post(
          uri,
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'resellerId': resellerId,
            'language': language.code,
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('AI daily summary failed: HTTP ${response.statusCode}.');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('AI daily summary returned invalid JSON.');
    }
    return MerchantDailySummaryReply.fromJson(decoded);
  }

  Future<MerchantExplainReply> explainTransaction({
    required String resellerId,
    required String reference,
    String? question,
    SezaAiLanguage language = SezaAiLanguage.fr,
  }) async {
    final uri = Uri.parse(_baseUrl).resolve(_explainPath);
    final response = await _client
        .post(
          uri,
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'resellerId': resellerId,
            'reference': reference,
            'question': question,
            'language': language.code,
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('AI explain failed: HTTP ${response.statusCode}.');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('AI explain returned invalid JSON.');
    }
    return MerchantExplainReply.fromJson(decoded);
  }

  Future<MerchantSuggestionsReply> smartSuggestions({
    required String resellerId,
    SezaAiLanguage language = SezaAiLanguage.fr,
  }) async {
    final uri = Uri.parse(_baseUrl).resolve(_suggestPath);
    final response = await _client
        .post(
          uri,
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'resellerId': resellerId,
            'language': language.code,
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('AI suggestions failed: HTTP ${response.statusCode}.');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('AI suggestions returned invalid JSON.');
    }
    return MerchantSuggestionsReply.fromJson(decoded);
  }

  Future<MerchantSupportReply> supportReply({
    required String message,
    SezaAiLanguage language = SezaAiLanguage.fr,
  }) async {
    final uri = Uri.parse(_baseUrl).resolve(_supportPath);
    final response = await _client
        .post(
          uri,
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'message': message,
            'language': language.code,
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('AI support reply failed: HTTP ${response.statusCode}.');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('AI support reply returned invalid JSON.');
    }
    return MerchantSupportReply.fromJson(decoded);
  }

  Future<MerchantVoiceCommandReply> voiceCommand({
    required String transcript,
    SezaAiLanguage language = SezaAiLanguage.fr,
  }) async {
    final uri = Uri.parse(_baseUrl).resolve(_voicePath);
    final response = await _client
        .post(
          uri,
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'transcript': transcript,
            'language': language.code,
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('AI voice command failed: HTTP ${response.statusCode}.');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('AI voice command returned invalid JSON.');
    }
    return MerchantVoiceCommandReply.fromJson(decoded);
  }
}
