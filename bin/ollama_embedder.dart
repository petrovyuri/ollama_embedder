import 'dart:io';

import 'package:args/args.dart';
import 'package:logging/logging.dart';
import 'package:ollama_embedder/config/cli_config.dart';
import 'package:ollama_embedder/config/default_config.dart';
import 'package:ollama_embedder/l10n/messages.dart';
import 'package:ollama_embedder/services/embedding_processor.dart';
import 'package:ollama_embedder/services/embedding_service.dart';
import 'package:ollama_embedder/services/ollama_checker.dart';
import 'package:path/path.dart' as path;

void main(List<String> arguments) async {
  final logger = Logger('Ollama Embedder');
  Logger.root.level = Level.ALL;
  Logger.root.onRecord.listen((record) {
    stdout.writeln(record.message);
  });

  // Initialize messages
  final messages = Messages.fromSystemLocale();

  // Define CLI arguments
  final parser = ArgParser()
    ..addFlag('help', abbr: 'h', negatable: false, help: messages.help)
    ..addOption('url', abbr: 'u', help: messages.urlOption)
    ..addOption('model', abbr: 'm', help: messages.modelOption)
    ..addOption('timeout', help: messages.timeoutOption)
    ..addOption('input', abbr: 'i', help: messages.inputPath)
    ..addOption('output', abbr: 'o', help: messages.outputPath)
    ..addFlag('verbose', abbr: 'v', help: messages.verbose)
    ..addOption(
      'mode',
      help: 'Text processing mode: technical or textual',
      allowed: ['technical', 'textual'],
    );

  try {
    final results = parser.parse(arguments);

    if (results['help'] as bool) {
      _printUsage(parser, logger, messages);
      return;
    }

    // Load default configuration from DefaultConfig
    var config = CliConfig.fromDefault();

    // Override with CLI arguments if provided
    config = config.copyWith(
      ollamaUrl: results['url'] as String?,
      ollamaModel: results['model'] as String?,
      ollamaTimeoutMs: results['timeout'] != null
          ? int.tryParse(results['timeout'] as String)
          : null,
      verbose: results['verbose'] as bool?,
      inputPath: results['input'] as String?,
      outputPath: results['output'] as String?,
      textProcessingMode: results['mode'] as String?,
    );

    // Input path is required
    if (config.inputPath.isEmpty) {
      logger
        ..severe('')
        ..severe('❌ Error: Input path is required')
        ..severe('')
        ..severe('Please specify input file or directory:')
        ..severe('  --input <path>  or  -i <path>')
        ..severe('');
      exit(1);
    }

    // Check Ollama installation
    logger.info(messages.checkingOllama);
    final isOllamaInstalled = await OllamaChecker.checkInstalled();

    if (!isOllamaInstalled) {
      logger
        ..warning('')
        ..warning(messages.ollamaNotInstalled)
        ..warning('')
        ..warning(messages.ollamaInstallInstructions)
        ..warning('')
        ..warning(messages.downloadAndInstall)
        ..warning('')
        ..warning(messages.afterInstall)
        ..warning(messages.startOllama)
        ..warning(messages.pullModel)
        ..warning('')
        ..warning(messages.detailedInstructions)
        ..warning('');
      exit(1);
    }

    logger.info(messages.ollamaInstalled);

    // Normalize path
    final normalizedInputPath = path.normalize(config.inputPath);

    // Check if path exists
    final inputFile = File(normalizedInputPath);
    final inputDir = Directory(normalizedInputPath);
    final isFile = await inputFile.exists();
    final isDirectory = await inputDir.exists();

    if (!isFile && !isDirectory) {
      logger.severe('${messages.pathNotFound}: $normalizedInputPath');
      exit(1);
    }

    // Check Ollama server availability
    final ollamaServerUrl = config.ollamaUrl;
    logger.info('${messages.checkingServer} ($ollamaServerUrl)...');
    final isServerAvailable = await OllamaChecker.checkServer(ollamaServerUrl);

    // If server is not available, exit with error
    if (!isServerAvailable) {
      logger
        ..warning('')
        ..warning('${messages.serverUnavailable} $ollamaServerUrl')
        ..warning('')
        ..warning(messages.ensureOllamaRunning)
        ..warning('  ollama serve')
        ..warning('')
        ..warning('${messages.checkUrl} (current: $ollamaServerUrl)')
        ..warning('');
      exit(1);
    }

    logger
      ..info(messages.serverAvailable)
      // Check if model is available
      ..info(messages.checkingModel);
    final isModelAvailable =
        await OllamaChecker.checkModel(ollamaServerUrl, config.ollamaModel);

    if (!isModelAvailable) {
      logger
        ..warning('')
        ..warning('${messages.modelNotAvailable}: ${config.ollamaModel}')
        ..warning('')
        ..warning(messages.pullModelCommand)
        ..warning('  ollama pull ${config.ollamaModel}')
        ..warning('');
      exit(1);
    }

    logger
      ..info(messages.modelAvailable)
      // Display settings information
      ..info(messages.settings);
    if (isFile) {
      logger.info('${messages.inputFile} $normalizedInputPath');
    } else if (isDirectory) {
      logger.info('${messages.inputDirectory} $normalizedInputPath');
    }
    // Determine actual output directory
    final actualOutputPath = config.outputPath.isNotEmpty
        ? config.outputPath
        : path.join(
            isFile ? path.dirname(normalizedInputPath) : normalizedInputPath,
            DefaultConfig.defaultOutputSubdir,
          );
    logger
      ..info('${messages.outputDirectory} $actualOutputPath')
      ..info(messages.provider)
      ..info('${messages.url} $ollamaServerUrl')
      ..info('${messages.model} ${config.ollamaModel}')
      ..info('');

    if (config.verbose) {
      logger.info('📋 Text processing mode: ${config.textProcessingMode}');
    }

    // Initialize services
    final embeddingService = EmbeddingService(config);

    // Create processor
    final processor = EmbeddingProcessor(
      targetDirectory:
          isFile ? path.dirname(normalizedInputPath) : normalizedInputPath,
      outputDirectory: config.outputPath.isNotEmpty ? config.outputPath : null,
      verbose: config.verbose,
      embeddingService: embeddingService,
      config: config,
    );

    // Start processing
    try {
      logger.info(messages.startingProcessing);
      final ProcessingResult result;
      if (isFile) {
        // Process single file
        result = await processor.processFile(normalizedInputPath);
      } else if (isDirectory) {
        // Process directory
        result = await processor.processDirectory();
      } else {
        logger
            .severe('${messages.pathNotFileOrDirectory}: $normalizedInputPath');
        exit(1);
      }

      logger
        ..info('')
        ..info('═══════════════════════════════════════════════════════')
        ..info('📊 PROCESSING RESULTS')
        ..info('═══════════════════════════════════════════════════════')
        ..info('✅ Processed files: ${result.processedCount}')
        ..info('🔢 Created embeddings: ${result.totalEmbeddings}');

      if (result.failedCount > 0) {
        logger.info('❌ Errors: ${result.failedCount}');
      }

      logger.info('═══════════════════════════════════════════════════════');

      if (result.errors.isNotEmpty) {
        logger
          ..info('')
          ..warning(messages.errorList);
        for (final error in result.errors) {
          logger.warning('   - $error');
        }
      }

      // Successful program completion
      logger.info('✅ Program completed successfully');
      exit(0);
    } on ModelNotFoundException catch (e) {
      logger
        ..info('')
        ..warning('⚠️  Model "${e.modelName}" not found in Ollama')
        ..warning('')
        ..warning('📥 To download the model, run the following command:')
        ..warning('   ollama pull ${e.modelName}')
        ..warning('')
        ..warning('After downloading the model, run the program again.');
      exit(1);
    } catch (e) {
      logger
        ..info('')
        ..severe('${messages.criticalError} $e');
      if (config.verbose) {
        logger.severe('Stack trace: ${StackTrace.current}');
      }
      exit(1);
    }
  } on FormatException catch (e) {
    logger
      ..severe(e.message)
      ..info('');
    _printUsage(parser, logger, messages);
    exit(1);
  }
}

/// Print usage instructions
void _printUsage(ArgParser parser, Logger logger, Messages messages) {
  logger
    ..info('${messages.cliTitle}\n')
    ..info(messages.usage)
    ..info('  dart run bin/embedding.dart [options]\n')
    ..info(messages.options)
    ..info(parser.usage)
    ..info('')
    ..info('Configuration:')
    ..info('  Default values are loaded from DefaultConfig')
    ..info('  CLI arguments override default values')
    ..info('')
    ..info('Examples:')
    ..info('  dart run bin/embedding.dart --input source')
    ..info(
        '  dart run bin/embedding.dart -i source -u http://localhost:11434 -m nomic-embed-text')
    ..info('  dart run bin/embedding.dart -i source --verbose --mode textual');
}
