/// Default configuration for the application
abstract class DefaultConfig {
  /// Ollama defaults
  /// Ollama server URL
  static const String ollamaUrl = 'http://localhost:11434';

  /// Ollama model for embeddings
  static const String ollamaModel = 'nomic-embed-text';

  /// Ollama request timeout in milliseconds
  static const int ollamaTimeoutMs = 60000;

  /// Files defaults
  /// Extension for embedding files
  static const String embeddingExtension = '.embedding.json';

  /// Maximum file size for processing (in bytes)
  static const int maxFileSize = 10485760;

  /// Encoding for reading files
  static const String encoding = 'utf-8';

  // Output directory name (relative to input)
  static const String defaultOutputSubdir = 'embedding_gen';

  /// Text processing mode default
  /// Options: 'technical' or 'textual'
  static const String defaultTextProcessingMode = 'technical';
}
