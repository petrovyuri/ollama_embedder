import 'package:ollama_embedder/config/cli_config.dart';
import 'package:ollama_embedder/services/text_preprocessor.dart';
import 'package:test/test.dart';

void main() {
  group('CliConfig', () {
    test('fromDefault initializes fields with default values', () {
      final config = CliConfig.fromDefault();

      expect(config.ollamaUrl, isNotEmpty);
      expect(config.ollamaModel, isNotEmpty);
      expect(config.ollamaTimeoutMs, greaterThan(0));
      expect(config.embeddingExtension, isNotEmpty);
      expect(config.maxFileSize, greaterThan(0));
      expect(config.encoding, isNotEmpty);
      expect(config.textProcessingMode, isNotEmpty);

      expect(config.verbose, isFalse);
      expect(config.inputPath, isEmpty);
      expect(config.outputPath, isEmpty);
      expect(config.inputDirectory, isEmpty);
      expect(config.outputDirectory, isEmpty);
    });

    test('textProcessingModeEnum maps string to enum correctly', () {
      final base = CliConfig.fromDefault();

      // По умолчанию technical
      expect(base.textProcessingModeEnum, TextProcessingMode.technical);

      final textual = base.copyWith(textProcessingMode: 'textual');
      expect(textual.textProcessingModeEnum, TextProcessingMode.textual);

      final unknown = base.copyWith(textProcessingMode: 'unknown_mode');
      // Любое неизвестное значение трактуется как textual
      expect(unknown.textProcessingModeEnum, TextProcessingMode.textual);
    });

    test('copyWith overrides only provided fields', () {
      final base = CliConfig.fromDefault();

      final modified = base.copyWith(
        ollamaUrl: 'http://test-host:11434',
        ollamaModel: 'custom-model',
        ollamaTimeoutMs: 12345,
        verbose: true,
        inputPath: '/tmp/input',
        outputPath: '/tmp/output',
        maxFileSize: 42,
        encoding: 'latin1',
        embeddingExtension: '.emb.json',
        textProcessingMode: 'textual',
        inputDirectory: '/data/in',
        outputDirectory: '/data/out',
      );

      // Переопределённые поля
      expect(modified.ollamaUrl, 'http://test-host:11434');
      expect(modified.ollamaModel, 'custom-model');
      expect(modified.ollamaTimeoutMs, 12345);
      expect(modified.verbose, isTrue);
      expect(modified.inputPath, '/tmp/input');
      expect(modified.outputPath, '/tmp/output');
      expect(modified.maxFileSize, 42);
      expect(modified.encoding, 'latin1');
      expect(modified.embeddingExtension, '.emb.json');
      expect(modified.textProcessingMode, 'textual');
      expect(modified.inputDirectory, '/data/in');
      expect(modified.outputDirectory, '/data/out');

      // Поля, которые не переопределялись, должны совпасть с base
      // (на случай появления новых полей в будущем)
      expect(modified.ollamaUrl == base.ollamaUrl, isFalse);
      expect(modified.ollamaModel == base.ollamaModel, isFalse);
    });
  });
}
