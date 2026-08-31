import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:seza_pos/config/seza_backend_config.dart';
import 'package:seza_pos/seza_ai/ai_language.dart';
import 'package:seza_pos/seza_ai/merchant_chat.dart';
import 'package:seza_pos/seza_ai/merchant_summary.dart';

class MerchantAiService {
  MerchantAiService({http.Client? client}) : _client = client ?? http.Client();

  static const String _proxyBase = String.fromEnvironment(
    'SEZA_AI_PROXY_BASE',
    defaultValue: SezaBackendConfig.apiBase,
  );
  static const String _proxyPath = String.fromEnvironment(
    'SEZA_AI_PROXY_PATH',
    defaultValue: '/api/ai/merchant-summary',
  );
  static const String _chatProxyPath = String.fromEnvironment(
    'SEZA_AI_CHAT_PROXY_PATH',
    defaultValue: '/api/ai/ask-seza',
  );
  static const String _openAiBase = String.fromEnvironment(
    'OPENAI_BASE_URL',
    defaultValue: 'https://api.openai.com/v1',
  );
  static const String _openAiApiKey = String.fromEnvironment(
    'OPENAI_API_KEY',
    defaultValue: '',
  );
  static const String _openAiModel = String.fromEnvironment(
    'OPENAI_MODEL',
    defaultValue: 'gpt-4o-mini',
  );
  static const bool _allowDirectOpenAiInRelease = bool.fromEnvironment(
    'SEZA_AI_ALLOW_DIRECT_OPENAI',
    defaultValue: false,
  );

  final http.Client _client;

  void dispose() {
    _client.close();
  }

  bool get hasProxy => _proxyBase.trim().isNotEmpty;

  bool get canUseDirectOpenAi {
    if (_openAiApiKey.trim().isEmpty) return false;
    return !kReleaseMode || _allowDirectOpenAiInRelease;
  }

  bool get isConfigured => hasProxy || canUseDirectOpenAi;

  Future<MerchantSummary> summarize(
    MerchantSummarySnapshot snapshot, {
    SezaAiLanguage preferredLanguage = SezaAiLanguage.ht,
  }) async {
    if (snapshot.totalOrders <= 0) {
      return MerchantSummary.localFallback(
        snapshot,
        preferredLanguage: preferredLanguage,
      );
    }

    try {
      if (hasProxy) {
        return await _summarizeViaProxy(
          snapshot,
          preferredLanguage: preferredLanguage,
        );
      }
      if (canUseDirectOpenAi) {
        return await _summarizeViaOpenAi(
          snapshot,
          preferredLanguage: preferredLanguage,
        );
      }
      return MerchantSummary.localFallback(
        snapshot,
        note: 'AI is not configured yet. Add a proxy or debug API key.',
        preferredLanguage: preferredLanguage,
      );
    } catch (error) {
      return MerchantSummary.localFallback(
        snapshot,
        note: 'AI summary unavailable: ${_friendlyError(error)}',
        preferredLanguage: preferredLanguage,
      );
    }
  }

  Future<MerchantChatReply> ask({
    required MerchantSummarySnapshot snapshot,
    required String question,
    List<MerchantChatMessage> history = const <MerchantChatMessage>[],
    SezaAiLanguage preferredLanguage = SezaAiLanguage.ht,
  }) async {
    final cleanQuestion = question.trim();
    if (cleanQuestion.isEmpty) {
      return MerchantChatReply.localFallback(
        snapshot: snapshot,
        question: question,
        preferredLanguage: preferredLanguage,
      );
    }

    try {
      if (hasProxy) {
        return await _askViaProxy(
          snapshot: snapshot,
          question: cleanQuestion,
          history: history,
          preferredLanguage: preferredLanguage,
        );
      }
      if (canUseDirectOpenAi) {
        return await _askViaOpenAi(
          snapshot: snapshot,
          question: cleanQuestion,
          history: history,
          preferredLanguage: preferredLanguage,
        );
      }
      return MerchantChatReply.localFallback(
        snapshot: snapshot,
        question: cleanQuestion,
        preferredLanguage: preferredLanguage,
      );
    } catch (_) {
      return MerchantChatReply.localFallback(
        snapshot: snapshot,
        question: cleanQuestion,
        preferredLanguage: preferredLanguage,
      );
    }
  }

  Future<MerchantSummary> _summarizeViaProxy(
    MerchantSummarySnapshot snapshot, {
    required SezaAiLanguage preferredLanguage,
  }) async {
    final uri = Uri.parse(_proxyBase).resolve(_proxyPath);
    final response = await _client
        .post(
          uri,
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            ...snapshot.toJson(),
            'language': preferredLanguage.code,
          }),
        )
        .timeout(const Duration(seconds: 20));

    final decoded = _tryDecodeJsonMap(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        _proxyErrorMessage(
          uri: uri,
          response: response,
          decoded: decoded,
          fallback: 'Proxy request failed.',
        ),
      );
    }
    if (decoded == null) {
      throw Exception(
        'AI proxy returned a non-JSON response from ${uri.path}.',
      );
    }

    final payload = _summaryPayload(decoded);
    final model =
        _optionalString(decoded['model']) ?? _optionalString(payload['model']);
    return MerchantSummary.fromJson(payload, source: 'proxy', model: model);
  }

  Future<MerchantChatReply> _askViaProxy({
    required MerchantSummarySnapshot snapshot,
    required String question,
    required List<MerchantChatMessage> history,
    required SezaAiLanguage preferredLanguage,
  }) async {
    final uri = Uri.parse(_proxyBase).resolve(_chatProxyPath);
    final response = await _client
        .post(
          uri,
          headers: const <String, String>{
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'question': question,
            'history': history.map((item) => item.toJson()).toList(),
            'snapshot': snapshot.toJson(),
            'language': preferredLanguage.code,
          }),
        )
        .timeout(const Duration(seconds: 20));

    final decoded = _tryDecodeJsonMap(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        _proxyErrorMessage(
          uri: uri,
          response: response,
          decoded: decoded,
          fallback: 'Proxy chat request failed.',
        ),
      );
    }
    if (decoded == null) {
      throw Exception(
        'AI proxy returned a non-JSON response from ${uri.path}.',
      );
    }

    final payload = _chatPayload(decoded);
    final model =
        _optionalString(decoded['model']) ?? _optionalString(payload['model']);
    return MerchantChatReply.fromJson(
      payload,
      source: 'proxy',
      model: model,
      fallbackLanguage: preferredLanguage,
    );
  }

  Future<MerchantSummary> _summarizeViaOpenAi(
    MerchantSummarySnapshot snapshot, {
    required SezaAiLanguage preferredLanguage,
  }) async {
    final uri = Uri.parse(_openAiBase).resolve('/responses');
    final response = await _client
        .post(
          uri,
          headers: <String, String>{
            'Authorization': 'Bearer $_openAiApiKey',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(
            _openAiRequestBody(snapshot, preferredLanguage: preferredLanguage),
          ),
        )
        .timeout(const Duration(seconds: 30));

    final decoded = _decodeJsonMap(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        decoded['error'] ??
            decoded['message'] ??
            'OpenAI request failed with HTTP ${response.statusCode}.',
      );
    }

    final rawText = _extractResponseText(decoded);
    if (rawText.isEmpty) {
      throw const FormatException('No structured summary returned.');
    }
    final payload = _decodeJsonMap(rawText);
    return MerchantSummary.fromJson(
      payload,
      source: 'openai',
      model: _openAiModel,
    );
  }

  Future<MerchantChatReply> _askViaOpenAi({
    required MerchantSummarySnapshot snapshot,
    required String question,
    required List<MerchantChatMessage> history,
    required SezaAiLanguage preferredLanguage,
  }) async {
    final uri = Uri.parse(_openAiBase).resolve('/responses');
    final response = await _client
        .post(
          uri,
          headers: <String, String>{
            'Authorization': 'Bearer $_openAiApiKey',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(
            _openAiChatRequestBody(
              snapshot: snapshot,
              question: question,
              history: history,
              preferredLanguage: preferredLanguage,
            ),
          ),
        )
        .timeout(const Duration(seconds: 30));

    final decoded = _decodeJsonMap(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        decoded['error'] ??
            decoded['message'] ??
            'OpenAI chat request failed with HTTP ${response.statusCode}.',
      );
    }

    final rawText = _extractResponseText(decoded);
    if (rawText.isEmpty) {
      throw const FormatException('No structured chat reply returned.');
    }
    final payload = _decodeJsonMap(rawText);
    return MerchantChatReply.fromJson(
      payload,
      source: 'openai',
      model: _openAiModel,
      fallbackLanguage: preferredLanguage,
    );
  }

  Map<String, dynamic> _openAiRequestBody(
    MerchantSummarySnapshot snapshot, {
    required SezaAiLanguage preferredLanguage,
  }) {
    final schema = <String, dynamic>{
      'type': 'object',
      'additionalProperties': false,
      'properties': <String, dynamic>{
        'headline': <String, dynamic>{'type': 'string'},
        'narrative': <String, dynamic>{'type': 'string'},
        'topCategory': <String, dynamic>{
          'anyOf': <Map<String, dynamic>>[
            <String, dynamic>{'type': 'string'},
            <String, dynamic>{'type': 'null'},
          ],
        },
        'takeaways': <String, dynamic>{
          'type': 'array',
          'items': <String, dynamic>{'type': 'string'},
        },
        'restockSuggestions': <String, dynamic>{
          'type': 'array',
          'items': <String, dynamic>{'type': 'string'},
        },
        'actionItems': <String, dynamic>{
          'type': 'array',
          'items': <String, dynamic>{'type': 'string'},
        },
        'riskNote': <String, dynamic>{
          'anyOf': <Map<String, dynamic>>[
            <String, dynamic>{'type': 'string'},
            <String, dynamic>{'type': 'null'},
          ],
        },
      },
      'required': <String>[
        'headline',
        'narrative',
        'topCategory',
        'takeaways',
        'restockSuggestions',
        'actionItems',
        'riskNote',
      ],
    };

    final prompt = <String, dynamic>{
      'task':
          'Summarize merchant POS performance for a Haitian small business.',
      'style': 'Be concrete, concise, and operational.',
      'language': _languagePrompt(preferredLanguage),
      'rules': <String>[
        'Use the provided POS data only.',
        'Do not mention JSON, prompts, or missing hidden data.',
        'Keep takeaways, restockSuggestions, and actionItems to at most 3 items each.',
        'If there is no meaningful risk signal, set riskNote to null.',
      ],
      'snapshot': snapshot.toJson(),
    };

    return <String, dynamic>{
      'model': _openAiModel,
      'input': <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'system',
          'content': <Map<String, dynamic>>[
            <String, dynamic>{
              'type': 'input_text',
              'text':
                  'You are SezaPay Merchant AI. Return practical retail insights for a merchant dashboard.',
            },
          ],
        },
        <String, dynamic>{
          'role': 'user',
          'content': <Map<String, dynamic>>[
            <String, dynamic>{'type': 'input_text', 'text': jsonEncode(prompt)},
          ],
        },
      ],
      'text': <String, dynamic>{
        'format': <String, dynamic>{
          'type': 'json_schema',
          'name': 'merchant_summary',
          'strict': true,
          'schema': schema,
        },
      },
      'max_output_tokens': 500,
    };
  }

  Map<String, dynamic> _openAiChatRequestBody({
    required MerchantSummarySnapshot snapshot,
    required String question,
    required List<MerchantChatMessage> history,
    required SezaAiLanguage preferredLanguage,
  }) {
    final schema = <String, dynamic>{
      'type': 'object',
      'additionalProperties': false,
      'properties': <String, dynamic>{
        'answer': <String, dynamic>{'type': 'string'},
        'followUps': <String, dynamic>{
          'type': 'array',
          'items': <String, dynamic>{'type': 'string'},
        },
      },
      'required': <String>['answer', 'followUps'],
    };

    final compactHistory = history
        .skip(history.length > 6 ? history.length - 6 : 0)
        .map((item) => item.toJson())
        .toList(growable: false);

    return <String, dynamic>{
      'model': _openAiModel,
      'input': <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'system',
          'content': <Map<String, dynamic>>[
            <String, dynamic>{
              'type': 'input_text',
              'text':
                  'You are Ask XSeza AI, a merchant assistant for a Haitian POS. Answer clearly using the supplied merchant data only. Keep follow-up suggestions short.',
            },
          ],
        },
        <String, dynamic>{
          'role': 'user',
          'content': <Map<String, dynamic>>[
            <String, dynamic>{
              'type': 'input_text',
              'text': jsonEncode(<String, dynamic>{
                'question': question,
                'history': compactHistory,
                'snapshot': snapshot.toJson(),
                'language': _languagePrompt(preferredLanguage),
              }),
            },
          ],
        },
      ],
      'text': <String, dynamic>{
        'format': <String, dynamic>{
          'type': 'json_schema',
          'name': 'merchant_chat_reply',
          'strict': true,
          'schema': schema,
        },
      },
      'max_output_tokens': 450,
    };
  }

  Map<String, dynamic> _summaryPayload(Map<String, dynamic> decoded) {
    final summary = decoded['summary'];
    if (summary is Map<String, dynamic>) return summary;

    final data = decoded['data'];
    if (data is Map<String, dynamic>) {
      final nestedSummary = data['summary'];
      if (nestedSummary is Map<String, dynamic>) return nestedSummary;
      return data;
    }
    return decoded;
  }

  Map<String, dynamic> _chatPayload(Map<String, dynamic> decoded) {
    final reply = decoded['reply'];
    if (reply is Map<String, dynamic>) return reply;

    final answer = decoded['answer'];
    if (answer != null) return decoded;

    final data = decoded['data'];
    if (data is Map<String, dynamic>) {
      final nestedReply = data['reply'];
      if (nestedReply is Map<String, dynamic>) return nestedReply;
      return data;
    }
    return decoded;
  }

  Map<String, dynamic> _decodeJsonMap(String body) {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Expected a JSON object.');
  }

  Map<String, dynamic>? _tryDecodeJsonMap(String body) {
    try {
      return _decodeJsonMap(body);
    } catch (_) {
      return null;
    }
  }

  String? _optionalString(dynamic value) {
    final text = (value ?? '').toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return null;
    return text;
  }

  String _extractResponseText(Map<String, dynamic> decoded) {
    final outputText = decoded['output_text'];
    if (outputText is String && outputText.trim().isNotEmpty) {
      return outputText.trim();
    }

    final output = decoded['output'];
    if (output is! List) return '';

    for (final item in output) {
      if (item is! Map) continue;
      final content = item['content'];
      if (content is! List) continue;
      for (final entry in content) {
        if (entry is! Map) continue;
        final text = entry['text'];
        if (text is String && text.trim().isNotEmpty) {
          return text.trim();
        }
        if (text is Map) {
          final value = text['value'];
          if (value is String && value.trim().isNotEmpty) {
            return value.trim();
          }
        }
      }
    }
    return '';
  }

  String _friendlyError(Object error) {
    final raw = error.toString().trim();
    if (raw.startsWith('Exception: ')) {
      return raw.substring('Exception: '.length).trim();
    }
    return raw;
  }

  String _proxyErrorMessage({
    required Uri uri,
    required http.Response response,
    required Map<String, dynamic>? decoded,
    required String fallback,
  }) {
    final explicit =
        _optionalString(decoded?['error']) ??
        _optionalString(decoded?['message']);
    if (explicit != null) return explicit;

    final path = uri.path.isEmpty ? '/' : uri.path;
    if (response.statusCode == 404) {
      return 'AI proxy route not found on ${uri.host}: POST $path';
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      return 'AI proxy rejected the request on ${uri.host}: HTTP ${response.statusCode}.';
    }
    if (response.statusCode >= 500) {
      return 'AI proxy server error on ${uri.host}: HTTP ${response.statusCode}.';
    }

    final snippet = _bodySnippet(response.body);
    if (snippet != null) {
      return '$fallback HTTP ${response.statusCode}: $snippet';
    }
    return '$fallback HTTP ${response.statusCode}.';
  }

  String? _bodySnippet(String body) {
    final compact = body
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .trim();
    if (compact.isEmpty) return null;
    return compact.length <= 140 ? compact : compact.substring(0, 140);
  }

  String _languagePrompt(SezaAiLanguage language) {
    switch (language) {
      case SezaAiLanguage.fr:
        return 'Respond in French.';
      case SezaAiLanguage.ht:
        return 'Respond in Haitian Creole.';
      case SezaAiLanguage.en:
        return 'Respond in English.';
    }
  }
}
