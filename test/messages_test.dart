import 'package:ollama_embedder/l10n/messages.dart';
import 'package:test/test.dart';

void main() {
  group('Messages', () {
    late Messages messages;

    setUp(() {
      messages = Messages.fromSystemLocale();
    });

    test('general getters return non-empty strings', () {
      expect(messages.version, isNotEmpty);
      expect(messages.help, isNotEmpty);
      expect(messages.verbose, isNotEmpty);
      expect(messages.nonInteractive, isNotEmpty);
      expect(messages.inputPath, isNotEmpty);
      expect(messages.outputPath, isNotEmpty);
      expect(messages.urlOption, isNotEmpty);
      expect(messages.modelOption, isNotEmpty);
      expect(messages.timeoutOption, isNotEmpty);
    });

    test('cli text getters return non-empty strings', () {
      expect(messages.cliTitle, isNotEmpty);
      expect(messages.usage, isNotEmpty);
      expect(messages.options, isNotEmpty);
      expect(messages.examples, isNotEmpty);
      expect(messages.interactiveMode, isNotEmpty);
      expect(messages.processSingleFile, isNotEmpty);
      expect(messages.nonInteractiveMode, isNotEmpty);
    });

    test('ollama related messages return non-empty strings', () {
      expect(messages.checkingOllama, isNotEmpty);
      expect(messages.ollamaInstalled, isNotEmpty);
      expect(messages.ollamaNotInstalled, isNotEmpty);
      expect(messages.ollamaInstallInstructions, isNotEmpty);
      expect(messages.downloadAndInstall, isNotEmpty);
      expect(messages.afterInstall, isNotEmpty);
      expect(messages.startOllama, isNotEmpty);
      expect(messages.pullModel, isNotEmpty);
      expect(messages.detailedInstructions, isNotEmpty);
      expect(messages.checkingServer, isNotEmpty);
      expect(messages.serverAvailable, isNotEmpty);
      expect(messages.serverUnavailable, isNotEmpty);
      expect(messages.ensureOllamaRunning, isNotEmpty);
      expect(messages.checkUrl, isNotEmpty);
      expect(messages.checkingModel, isNotEmpty);
      expect(messages.modelAvailable, isNotEmpty);
      expect(messages.modelNotAvailable, isNotEmpty);
      expect(messages.pullModelCommand, isNotEmpty);
    });

    test('interactive mode and settings messages return non-empty strings', () {
      expect(messages.interactiveModeTitle, isNotEmpty);
      expect(messages.enterInputPath, isNotEmpty);
      expect(messages.pathCannotBeEmpty, isNotEmpty);
      expect(messages.pathNotFound, isNotEmpty);
      expect(messages.enterOutputPath, isNotEmpty);
      expect(messages.settings, isNotEmpty);
      expect(messages.settingsLoadedFromConfig, isNotEmpty);
      expect(messages.inputFile, isNotEmpty);
      expect(messages.inputDirectory, isNotEmpty);
      expect(messages.outputDirectory, isNotEmpty);
      expect(messages.defaultOutputFolder, isNotEmpty);
      expect(messages.provider, isNotEmpty);
      expect(messages.url, isNotEmpty);
      expect(messages.model, isNotEmpty);
    });

    test('processing and error messages return non-empty strings', () {
      expect(messages.startingProcessing, isNotEmpty);
      expect(messages.processingComplete, isNotEmpty);
      expect(messages.processedFiles, isNotEmpty);
      expect(messages.errors, isNotEmpty);
      expect(messages.errorList, isNotEmpty);
      expect(messages.criticalError, isNotEmpty);
      expect(messages.nonInteractiveInputRequired, isNotEmpty);
      expect(messages.pathNotFileOrDirectory, isNotEmpty);
    });

    test('ollamaConnectionFailed formats url into message', () {
      const url = 'http://localhost:11434';
      final msg = messages.ollamaConnectionFailed(url);

      expect(msg, contains(url));
      expect(msg, contains('ollama serve'));
    });

    test('config messages and language code are correct', () {
      expect(messages.configFileCreated, isNotEmpty);
      expect(messages.configNote, contains('config.yaml'));
      expect(messages.languageCode, equals('en'));
    });
  });
}
