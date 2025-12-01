import 'dart:convert';
import 'dart:io';

import 'package:logging/logging.dart';
import 'package:ollama_embedder/config/cli_config.dart';
import 'package:ollama_embedder/models/embedding_chunk.dart';
import 'package:ollama_embedder/services/chunking_service.dart';
import 'package:ollama_embedder/services/embedding_service.dart';
import 'package:ollama_embedder/services/text_preprocessor.dart';
import 'package:path/path.dart' as path;

/// Processor for creating embeddings from files
class EmbeddingProcessor {
  EmbeddingProcessor({
    required this.targetDirectory,
    required this.embeddingService,
    required this.config,
    this.outputDirectory,
    this.verbose = false,
    this.enableChunking = true,
    ChunkingService? chunkingService,
  }) : _chunkingService = chunkingService ?? ChunkingService();
  static final _logger = Logger('EmbeddingProcessor');
  final String targetDirectory;
  final String? outputDirectory;
  final bool verbose;
  final bool enableChunking;
  final EmbeddingService embeddingService;
  final CliConfig config;
  final ChunkingService _chunkingService;

  int _processedCount = 0;
  int _failedCount = 0;
  int _totalEmbeddings = 0;
  final List<String> _errors = [];

  /// Process a single file
  Future<ProcessingResult> processFile(String filePath) async {
    _processedCount = 0;
    _failedCount = 0;
    _totalEmbeddings = 0;
    _errors.clear();

    final file = File(filePath);
    if (!await file.exists()) {
      throw Exception('File not found: $filePath');
    }

    // Set targetDirectory as the parent directory of the file
    final actualTargetDirectory = path.dirname(filePath);

    _logger.info('📝 Processing file: $filePath');
    if (verbose) {
      _logger
        ..fine('🔍 [VERBOSE] Absolute path: ${file.absolute.path}')
        ..fine('🔍 [VERBOSE] Parent directory: $actualTargetDirectory');
    }

    // Process file
    try {
      await _processFile(file, actualTargetDirectory);
      _processedCount++;
    } catch (e) {
      _failedCount++;
      // Check if it's a ModelNotFoundException to provide better error message
      if (e is ModelNotFoundException) {
        final error = 'Error processing ${file.path}: ${e.toString()}';
        _errors.add(error);
        _logger.warning('❌ $error');
        // Re-throw to be handled at higher level with command instruction
        rethrow;
      }
      final error = 'Error processing ${file.path}: $e';
      _errors.add(error);
      _logger.warning('❌ $error');
    }

    return ProcessingResult(
      processedCount: _processedCount,
      failedCount: _failedCount,
      totalEmbeddings: _totalEmbeddings,
      errors: List.unmodifiable(_errors),
    );
  }

  /// Process all files in the target directory
  Future<ProcessingResult> processDirectory() async {
    _processedCount = 0;
    _failedCount = 0;
    _totalEmbeddings = 0;
    _errors.clear();

    final targetDir = Directory(targetDirectory);
    if (!await targetDir.exists()) {
      throw Exception('Target directory not found: $targetDirectory');
    }

    _logger.info('📁 Starting directory processing: $targetDirectory');
    if (verbose) {
      _logger.fine(
        '🔍 [VERBOSE] Absolute path: ${Directory(targetDirectory).absolute.path}',
      );
    }

    // Recursive traversal of all files
    await _processDirectoryRecursive(targetDir);

    return ProcessingResult(
      processedCount: _processedCount,
      failedCount: _failedCount,
      totalEmbeddings: _totalEmbeddings,
      errors: List.unmodifiable(_errors),
    );
  }

  /// Recursive directory processing
  Future<void> _processDirectoryRecursive(Directory dir) async {
    await for (final entity in dir.list(recursive: true)) {
      if (entity is File) {
        try {
          await _processFile(entity);
          _processedCount++;
        } catch (e) {
          _failedCount++;
          // Check if it's a ModelNotFoundException to provide better error message
          if (e is ModelNotFoundException) {
            final error = 'Error processing ${entity.path}: ${e.toString()}';
            _errors.add(error);
            _logger.warning('❌ $error');
            // Re-throw to be handled at higher level with command instruction
            rethrow;
          }
          final error = 'Error processing ${entity.path}: $e';
          _errors.add(error);
          _logger.warning('❌ $error');
        }
      }
    }
  }

  /// Process a single file
  Future<void> _processFile(File file, [String? baseDirectory]) async {
    final baseDir = baseDirectory ?? targetDirectory;
    // Skip binary and service files
    if (_shouldSkipFile(file)) {
      if (verbose) {
        _logger.fine(
          '⏭️  [VERBOSE] Skipped file: ${file.path} (binary or service)',
        );
      } else {
        _logger.info('⏭️  Skipped file: ${file.path}');
      }
      return;
    }

    // Check file size against configured maximum
    final fileSize = await file.length();
    if (fileSize > config.maxFileSize) {
      final maxMb = (config.maxFileSize / (1024 * 1024)).toStringAsFixed(2);
      final actualMb = (fileSize / (1024 * 1024)).toStringAsFixed(2);
      final message =
          'File is too large: ${file.path} ($actualMb MB). Max allowed size is $maxMb MB.';
      if (verbose) {
        _logger.severe('❌ [VERBOSE] $message');
      } else {
        _logger.severe('❌ $message');
      }
      throw Exception(message);
    }

    _logger.info('📝 Processing file: ${file.path}');
    if (verbose) {
      _logger.fine('🔍 [VERBOSE] File size: $fileSize bytes');
    }

    // Read file content
    if (verbose) {
      _logger.fine('🔍 [VERBOSE] Reading file content...');
    }

    String content;
    try {
      content = await file.readAsString();
    } catch (e) {
      // If file cannot be read as UTF-8 (binary file), skip it
      if (e.toString().contains('Failed to decode') ||
          e.toString().contains('utf-8')) {
        if (verbose) {
          _logger.fine(
            '⏭️  [VERBOSE] Skipped binary file (not UTF-8): ${file.path}',
          );
        } else {
          _logger.info('⏭️  Skipped file: ${file.path} (binary)');
        }
        return;
      }
      // For other errors, rethrow
      rethrow;
    }

    if (content.trim().isEmpty) {
      _logger.warning('⚠️  File is empty: ${file.path}');
      return;
    }
    if (verbose) {
      _logger.fine(
        '🔍 [VERBOSE] Content read, length: ${content.length} characters',
      );
    }

    // Clean text before vectorization
    if (verbose) {
      _logger.fine('🔍 [VERBOSE] Cleaning text...');
    }
    content = cleanText(content, mode: config.textProcessingModeEnum);
    if (verbose) {
      _logger
        ..fine(
          '🔍 [VERBOSE] Text cleaned, length: ${content.length} characters',
        )
        ..fine(
            '🔍 [VERBOSE] Processing mode: ${config.textProcessingModeEnum}');
    }

    if (content.trim().isEmpty) {
      _logger.warning('⚠️  File became empty after cleaning: ${file.path}');
      return;
    }

    // Split into chunks
    final chunks = enableChunking
        ? _chunkingService.chunkText(content)
        : [
            TextChunk(
              content: content,
              chunkId: 0,
              section: 'full_doc',
              type: 'text',
            ),
          ];

    if (verbose) {
      _logger.fine('🔍 [VERBOSE] Text split into ${chunks.length} chunks');
    }

    // Generate embeddings for each chunk
    _logger.info(
      '🔢 Creating embeddings for ${chunks.length} chunks: ${file.path}',
    );
    final embeddingChunks = <EmbeddingChunk>[];
    final createdAt = DateTime.now().toIso8601String();
    final relativePath = path.relative(file.path, from: baseDir);
    final docId = relativePath.replaceAll(Platform.pathSeparator, '/');

    for (var i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      if (verbose) {
        _logger.fine(
          '🔍 [VERBOSE] Processing chunk ${i + 1}/${chunks.length} '
          '(size: ${chunk.content.length} characters, section: ${chunk.section}, type: ${chunk.type})',
        );
      } else if (chunks.length > 1) {
        // Show progress for multiple chunks
        _logger.info('📊 Processing chunk ${i + 1}/${chunks.length}...');
      }

      // Add delay between requests to avoid overwhelming Ollama server
      // Longer delay for the first chunk to let Ollama initialize
      if (i == 0) {
        await Future.delayed(const Duration(milliseconds: 1000));
      } else {
        await Future.delayed(const Duration(milliseconds: 300));
      }

      final startTime = DateTime.now();
      List<double> embedding;
      try {
        embedding = await embeddingService.generateEmbedding(chunk.content);
      } catch (e) {
        // Log detailed error for debugging
        final errorStr = e.toString().toLowerCase();
        _logger.severe(
          '❌ Failed to create embedding for chunk ${i + 1}/${chunks.length} '
          '(size: ${chunk.content.length} chars, section: ${chunk.section}): $e',
        );

        // If it's a "llama runner process no longer running" error,
        // add extra delay before retrying to let Ollama recover
        if (errorStr.contains('llama runner process') ||
            errorStr.contains('no longer running')) {
          _logger.warning('⏳ Waiting 3 seconds for Ollama to recover...');
          await Future.delayed(const Duration(seconds: 3));
        }

        // For EOF errors, suggest checking Ollama server
        if (errorStr.contains('eof') && chunks.length > 1) {
          _logger.warning(
            '💡 Tip: If EOF errors persist, try processing files one at a time '
            'or restart Ollama server',
          );
        }

        rethrow;
      }
      final duration = DateTime.now().difference(startTime);

      if (verbose) {
        _logger.fine(
          '🔍 [VERBOSE] Embedding created for chunk ${i + 1} '
          '(dimension: ${embedding.length}, time: ${duration.inMilliseconds} ms)',
        );
      }

      // Remove all line breaks (\r\n, \r, \n) from content before saving
      // Replace with spaces to prevent words from merging
      var cleanContent = chunk.content;

      // Remove all line breaks - process in order: \r\n first, then \r, then \n
      // This ensures we catch all combinations including those from code blocks
      // Use replaceAll with strings first (faster), then regex for whitespace normalization
      cleanContent = cleanContent.replaceAll(
        '\r\n',
        ' ',
      ); // Windows line breaks first
      cleanContent = cleanContent.replaceAll('\r', ' '); // Mac line breaks
      cleanContent = cleanContent.replaceAll('\n', ' '); // Unix line breaks

      // Normalize all whitespace (multiple spaces, tabs, etc.) to single space
      cleanContent = cleanContent.replaceAll(RegExp(r'\s+'), ' ');

      // Remove leading/trailing whitespace
      cleanContent = cleanContent.trim();

      // Final verification: ensure no line breaks remain (defensive check)
      if (cleanContent.contains('\r') || cleanContent.contains('\n')) {
        // If somehow line breaks remain, remove them again
        cleanContent = cleanContent
            .replaceAll(RegExp(r'[\r\n]+'), ' ')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
      }

      // Create metadata map
      final metadata = <String, dynamic>{
        'source': docId,
        'section': chunk.section,
        'type': chunk.type,
        'created_at': createdAt,
      };

      // Create embedding chunk
      final embeddingChunk = EmbeddingChunk(
        docId: docId,
        chunkId: chunk.chunkId,
        cleanContent: cleanContent,
        vector: embedding,
        metadata: metadata,
      );

      embeddingChunks.add(embeddingChunk);
    }

    _logger.info(
      '✅ Created ${embeddingChunks.length} embeddings for: ${file.path}',
    );

    // Update total embeddings count
    _totalEmbeddings += embeddingChunks.length;

    // Save chunks to file
    if (verbose) {
      _logger.fine('🔍 [VERBOSE] Starting to save chunks to file...');
    }
    await _saveEmbeddingChunksToFile(file, embeddingChunks, baseDir);
    _logger.info('💾 Chunks saved to file for: ${file.path}');
    if (verbose) {
      final actualOutputDirectory =
          outputDirectory ?? path.join(targetDirectory, 'embedding_gen');
      final outputPath = path.join(
        actualOutputDirectory,
        path.relative(file.path, from: baseDir),
      );
      _logger.fine(
        '🔍 [VERBOSE] File saved at path: $outputPath.embedding.json',
      );
    }
  }

  /// Check if file should be skipped
  bool _shouldSkipFile(File file) {
    final fileName = path.basename(file.path);
    final extension = path.extension(file.path).toLowerCase();
    final filePath = file.path.toLowerCase();

    // Skip service files
    if (fileName.startsWith('.') ||
        fileName == 'LICENSE' ||
        fileName == 'README.md') {
      return true;
    }

    // Skip already processed embedding files
    if (filePath.endsWith('.embedding.json')) {
      return true;
    }

    // Skip binary files
    final binaryExtensions = [
      '.png',
      '.jpg',
      '.jpeg',
      '.gif',
      '.ico',
      '.svg',
      '.pdf',
      '.zip',
      '.tar',
      '.gz',
      '.dill',
      '.bundle',
      '.exe',
      '.dll',
      '.so',
      '.dylib',
      '.bin',
      '.dat',
      '.db',
      '.sqlite',
      '.sqlite3',
    ];
    if (binaryExtensions.contains(extension)) {
      return true;
    }

    return false;
  }

  /// Save embedding chunks to file
  Future<void> _saveEmbeddingChunksToFile(
    File originalFile,
    List<EmbeddingChunk> chunks,
    String baseDirectory,
  ) async {
    // Use specified directory or embedding_gen by default
    final actualOutputDirectory =
        outputDirectory ?? path.join(targetDirectory, 'embedding_gen');

    // Save to specified directory
    final relativePath = path.relative(originalFile.path, from: baseDirectory);
    final outputPath = path.join(actualOutputDirectory, relativePath);
    final outputFile = File('$outputPath.embedding.json');
    await outputFile.parent.create(recursive: true);

    // Save array of chunks in JSON format
    final chunksJson = chunks.map((chunk) => chunk.toJson()).toList();
    await outputFile.writeAsString(jsonEncode(chunksJson));
  }
}

/// Processing result
class ProcessingResult {
  ProcessingResult({
    required this.processedCount,
    required this.failedCount,
    required this.totalEmbeddings,
    required this.errors,
  });
  final int processedCount;
  final int failedCount;
  final int totalEmbeddings;
  final List<String> errors;
}
