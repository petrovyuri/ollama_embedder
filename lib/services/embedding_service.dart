import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:ollama_embedder/config/cli_config.dart';
import 'package:ollama_embedder/l10n/messages.dart';

/// Exception thrown when Ollama model is not found
class ModelNotFoundException implements Exception {
  ModelNotFoundException(this.modelName);
  final String modelName;

  @override
  String toString() => 'Model "$modelName" not found';
}

/// Service for generating embeddings via Ollama
class EmbeddingService {
  EmbeddingService(this._config);
  final CliConfig _config;
  static final _logger = Logger('EmbeddingService');

  /// Generate embedding for text via Ollama with retry logic
  Future<List<double>> generateEmbedding(String text) async {
    const maxRetries = 3;
    const retryDelay = Duration(seconds: 3);

    // Log text size for debugging (only if text is large)
    if (text.length > 10000) {
      _logger.fine('📏 Large text chunk: ${text.length} characters');
    }

    for (var attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        return await _generateEmbeddingOnce(text);
      } catch (e) {
        // Re-throw ModelNotFoundException immediately (no retry)
        if (e is ModelNotFoundException) {
          rethrow;
        }

        // Check if it's a retryable error
        final isRetryable = _isRetryableError(e);

        if (attempt < maxRetries && isRetryable) {
          // Check if it's a "llama runner process" error - needs longer delay
          final errorStr = e.toString().toLowerCase();
          final isRunnerError = errorStr.contains('llama runner process') ||
              errorStr.contains('no longer running');

          // Wait before retry with exponential backoff
          // Longer delay for runner errors
          final baseDelay = isRunnerError
              ? Duration(seconds: retryDelay.inSeconds * 2)
              : retryDelay;
          final delay =
              Duration(milliseconds: baseDelay.inMilliseconds * attempt);

          final errorPreview = e.toString().length > 150
              ? '${e.toString().substring(0, 150)}...'
              : e.toString();
          _logger.warning(
            '⚠️  Attempt $attempt of $maxRetries failed, retrying in ${delay.inSeconds}s: $errorPreview',
          );
          await Future.delayed(delay);
          _logger.info('🔄 Retrying attempt $attempt of $maxRetries...');
          continue;
        }

        // Last attempt or non-retryable error - rethrow
        if (attempt >= maxRetries) {
          final errorStr = e.toString().toLowerCase();
          final isEofError =
              errorStr.contains('eof') || errorStr.contains('connection');

          _logger.severe(
            '❌ All $maxRetries attempts exhausted. Last error: $e '
            '(text size: ${text.length} chars)',
          );

          if (isEofError) {
            _logger.warning(
              '💡 Tip: EOF errors often indicate Ollama server instability. '
              'Try restarting Ollama: ollama serve',
            );
          }
        }
        rethrow;
      }
    }

    // This should never be reached, but just in case
    throw Exception('Failed to generate embedding after $maxRetries attempts');
  }

  /// Check if error is retryable (temporary errors)
  bool _isRetryableError(dynamic error) {
    final errorStr = error.toString().toLowerCase();
    return errorStr.contains('eof') ||
        errorStr.contains('timeout') ||
        errorStr.contains('500') ||
        errorStr.contains('connection') ||
        errorStr.contains('socket');
  }

  /// Generate embedding for text via Ollama (single attempt)
  Future<List<double>> _generateEmbeddingOnce(String text) async {
    final ollamaUrl = _config.ollamaUrl;
    final model = _config.ollamaModel;
    final timeout = Duration(milliseconds: _config.ollamaTimeoutMs);

    try {
      final response = await http
          .post(
            Uri.parse('$ollamaUrl/api/embeddings'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'model': model, 'prompt': text}),
          )
          .timeout(timeout);

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final embedding = json['embedding'] as List;
        return embedding.cast<double>();
      } else if (response.statusCode == 404) {
        // Try to extract model name from error message
        final responseBody = response.body;
        String? extractedModel;
        try {
          final errorJson = jsonDecode(responseBody) as Map<String, dynamic>;
          final errorMessage = errorJson['error'] as String? ?? '';
          // Try to extract model name from error message like: "model \"mxbai-embed-large\" not found"
          final modelMatch =
              RegExp(r'model\s+"([^"]+)"').firstMatch(errorMessage);
          if (modelMatch != null) {
            extractedModel = modelMatch.group(1);
          }
        } catch (_) {
          // If parsing fails, use the model from config
        }
        final modelToPull = extractedModel ?? model;
        throw ModelNotFoundException(modelToPull);
      } else if (response.statusCode == 500) {
        // Try to extract more information from error
        String errorMessage = 'Ollama API error: 500';
        try {
          final errorJson = jsonDecode(response.body) as Map<String, dynamic>;
          final error = errorJson['error'] as String? ?? '';
          errorMessage = 'Ollama API error: 500 - $error';

          // Check if it's a model-related error
          if (error.toLowerCase().contains('model') ||
              error.toLowerCase().contains('not found')) {
            throw ModelNotFoundException(_config.ollamaModel);
          }
        } catch (e) {
          // If it's already ModelNotFoundException, rethrow it
          if (e is ModelNotFoundException) {
            rethrow;
          }
          // Otherwise use the response body
          errorMessage =
              'Ollama API error: ${response.statusCode} - ${response.body}';
        }
        throw Exception(errorMessage);
      } else {
        throw Exception(
            'Ollama API error: ${response.statusCode} - ${response.body}');
      }
    } on TimeoutException {
      throw Exception('Ollama API request timeout after ${timeout.inSeconds}s');
    } on http.ClientException catch (e) {
      // Handle HTTP client errors (connection issues, EOF, etc.)
      final errorMsg = e.message.toLowerCase();
      if (errorMsg.contains('connection refused') ||
          errorMsg.contains('failed host lookup')) {
        final messages = Messages.fromSystemLocale();
        throw Exception(messages.ollamaConnectionFailed(ollamaUrl));
      }
      // EOF and other connection errors are retryable
      throw Exception('Ollama API connection error: ${e.message}');
    } catch (e) {
      // Re-throw ModelNotFoundException as-is
      if (e is ModelNotFoundException) {
        rethrow;
      }
      if (e.toString().contains('Failed host lookup') ||
          e.toString().contains('Connection refused')) {
        final messages = Messages.fromSystemLocale();
        throw Exception(messages.ollamaConnectionFailed(ollamaUrl));
      }
      throw Exception('Error generating embedding via Ollama: $e');
    }
  }
}
