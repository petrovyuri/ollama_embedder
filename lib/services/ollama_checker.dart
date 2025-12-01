import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Class for checking Ollama installation and availability
class OllamaChecker {
  /// Check Ollama installation
  ///
  /// Returns `true` if Ollama is installed and available in the system,
  /// otherwise returns `false`.
  static Future<bool> checkInstalled() async {
    try {
      final result = await Process.run(
          'ollama',
          [
            '--version',
          ],
          runInShell: true);
      return result.exitCode == 0;
    } catch (e) {
      return false;
    }
  }

  /// Check Ollama server availability
  ///
  /// [url] - Ollama server URL (e.g., 'http://localhost:11434')
  /// [timeoutSeconds] - Timeout for the check in seconds (default: 5)
  ///
  /// Returns `true` if server is available and responds to requests,
  /// otherwise returns `false`.
  static Future<bool> checkServer(String url, {int timeoutSeconds = 5}) async {
    try {
      final client = HttpClient()
        ..connectionTimeout = Duration(seconds: timeoutSeconds);

      final uri = Uri.parse('$url/api/tags');
      final request = await client.getUrl(uri);
      final response = await request.close().timeout(
        Duration(seconds: timeoutSeconds),
        onTimeout: () {
          client.close();
          throw TimeoutException(
            'Connection timeout after $timeoutSeconds seconds',
          );
        },
      );

      final statusCode = response.statusCode;
      client.close();
      return statusCode == 200;
    } on TimeoutException {
      return false;
    } on SocketException {
      // Connection refused, host not found, etc.
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Check if a specific model is available in Ollama
  ///
  /// [url] - Ollama server URL (e.g., 'http://localhost:11434')
  /// [modelName] - Name of the model to check (e.g., 'mxbai-embed-large')
  /// [timeoutSeconds] - Timeout for the check in seconds (default: 5)
  ///
  /// Returns `true` if model is available, otherwise returns `false`.
  static Future<bool> checkModel(
    String url,
    String modelName, {
    int timeoutSeconds = 5,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$url/api/tags'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(Duration(seconds: timeoutSeconds));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final models = json['models'] as List?;
        if (models != null) {
          for (final model in models) {
            final modelMap = model as Map<String, dynamic>;
            final name = modelMap['name'] as String?;
            if (name != null) {
              // Check for exact match or if model name starts with the requested model name
              // (Ollama model names can include tags like "mxbai-embed-large:latest")
              if (name == modelName || name.startsWith('$modelName:')) {
                return true;
              }
            }
          }
        }
        return false;
      }
      return false;
    } on TimeoutException {
      return false;
    } on SocketException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
