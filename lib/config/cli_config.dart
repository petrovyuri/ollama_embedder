import 'package:ollama_embedder/config/default_config.dart';
import 'package:ollama_embedder/services/text_preprocessor.dart';

/// Configuration for the CLI
class CliConfig {
  CliConfig({
    required this.embeddingExtension,
    required this.encoding,
    required this.inputDirectory,
    required this.inputPath,
    required this.maxFileSize,
    required this.mode,
    required this.outputDirectory,
    required this.outputPath,
    required this.textProcessingMode,
    required this.verbose,
    required this.ollamaUrl,
    required this.ollamaModel,
    required this.ollamaTimeoutMs,
  });

  /// Create CliConfig from DefaultConfig with default values
  factory CliConfig.fromDefault() {
    return CliConfig(
      ollamaUrl: DefaultConfig.ollamaUrl,
      ollamaModel: DefaultConfig.ollamaModel,
      ollamaTimeoutMs: DefaultConfig.ollamaTimeoutMs,
      embeddingExtension: DefaultConfig.embeddingExtension,
      maxFileSize: DefaultConfig.maxFileSize,
      encoding: DefaultConfig.encoding,
      textProcessingMode: DefaultConfig.defaultTextProcessingMode,
      verbose: false,
      inputPath: '',
      outputPath: '',
      mode: DefaultConfig.defaultTextProcessingMode,
      inputDirectory: '',
      outputDirectory: '',
    );
  }

  /// Ollama server URL
  final String ollamaUrl;

  /// Ollama model for embeddings
  final String ollamaModel;

  /// Ollama request timeout in milliseconds
  final int ollamaTimeoutMs;

  /// Verbose mode
  final bool verbose;

  /// Input path
  final String inputPath;

  /// Output path
  final String outputPath;

  /// Mode
  final String mode;

  /// Encoding
  final String encoding;

  /// Maximum file size
  final int maxFileSize;
  final String embeddingExtension;

  /// Text processing mode
  final String textProcessingMode;

  /// Output directory
  final String outputDirectory;

  /// Input directory
  final String inputDirectory;

  /// CopyWith method
  CliConfig copyWith({
    String? ollamaUrl,
    String? ollamaModel,
    int? ollamaTimeoutMs,
    bool? verbose,
    String? inputPath,
    String? outputPath,
    String? mode,
    String? encoding,
    int? maxFileSize,
    String? embeddingExtension,
    String? textProcessingMode,
    String? outputDirectory,
    String? inputDirectory,
  }) {
    return CliConfig(
      ollamaUrl: ollamaUrl ?? this.ollamaUrl,
      ollamaModel: ollamaModel ?? this.ollamaModel,
      ollamaTimeoutMs: ollamaTimeoutMs ?? this.ollamaTimeoutMs,
      verbose: verbose ?? this.verbose,
      inputPath: inputPath ?? this.inputPath,
      outputPath: outputPath ?? this.outputPath,
      mode: mode ?? this.mode,
      encoding: encoding ?? this.encoding,
      maxFileSize: maxFileSize ?? this.maxFileSize,
      embeddingExtension: embeddingExtension ?? this.embeddingExtension,
      textProcessingMode: textProcessingMode ?? this.textProcessingMode,
      outputDirectory: outputDirectory ?? this.outputDirectory,
      inputDirectory: inputDirectory ?? this.inputDirectory,
    );
  }

  /// Get TextProcessingMode from textProcessingMode string
  TextProcessingMode get textProcessingModeEnum {
    if (textProcessingMode == 'technical') {
      return TextProcessingMode.technical;
    }
    return TextProcessingMode.textual;
  }
}
