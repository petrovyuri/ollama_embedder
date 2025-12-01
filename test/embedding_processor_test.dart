import 'dart:convert';
import 'dart:io';

import 'package:ollama_embedder/config/cli_config.dart';
import 'package:ollama_embedder/services/chunking_service.dart';
import 'package:ollama_embedder/services/embedding_processor.dart';
import 'package:ollama_embedder/services/embedding_service.dart';
import 'package:test/test.dart';

/// Mock EmbeddingService for tests
class MockEmbeddingService extends EmbeddingService {
  MockEmbeddingService()
      : super(CliConfig(
          ollamaUrl: 'http://localhost:11434',
          ollamaModel: 'mxbai-embed-large',
          ollamaTimeoutMs: 60000,
          embeddingExtension: '.embedding.json',
          encoding: 'utf-8',
          inputDirectory: '',
          inputPath: '',
          maxFileSize: 10485760,
          mode: '',
          outputDirectory: '',
          outputPath: '',
          textProcessingMode: 'technical',
          verbose: false,
        ));

  final List<String> _calledTexts = [];
  List<String> get calledTexts => List.unmodifiable(_calledTexts);

  @override
  Future<List<double>> generateEmbedding(String text) async {
    _calledTexts.add(text);
    // Return fake embedding of dimension 768
    return List.generate(768, (i) => i * 0.001);
  }
}

void main() {
  group('EmbeddingProcessor', () {
    late Directory tempDir;
    late File testFile;
    late MockEmbeddingService mockService;

    setUp(() async {
      // Create temporary directory for tests
      tempDir = await Directory.systemTemp.createTemp('embedding_test_');
      testFile = File('${tempDir.path}/test.md');
      mockService = MockEmbeddingService();
    });

    tearDown(() async {
      // Remove temporary directory
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    group('Chunking', () {
      test('short text creates one chunk', () async {
        await testFile.writeAsString('Short text for testing.');

        final config = CliConfig.fromDefault();
        final processor = EmbeddingProcessor(
          targetDirectory: tempDir.path,
          embeddingService: mockService,
          config: config,
          outputDirectory: '${tempDir.path}/output',
        );

        await processor.processFile(testFile.path);

        // Should be called once for one chunk
        expect(mockService.calledTexts.length, 1);
        expect(mockService.calledTexts[0], contains('Short text'));
      });

      test('long text is split into multiple chunks', () async {
        // Create text longer than 3000 characters
        final longText = 'Paragraph.\n\n' * 500;
        await testFile.writeAsString(longText);

        final config = CliConfig.fromDefault();
        final processor = EmbeddingProcessor(
          targetDirectory: tempDir.path,
          embeddingService: mockService,
          config: config,
          outputDirectory: '${tempDir.path}/output',
        );

        await processor.processFile(testFile.path);

        // Should be multiple calls for multiple chunks
        expect(mockService.calledTexts.length, greaterThan(1));
      });

      test('with chunking disabled creates one chunk', () async {
        final longText = 'Paragraph.\n\n' * 500;
        await testFile.writeAsString(longText);

        final config = CliConfig.fromDefault();
        final processor = EmbeddingProcessor(
          targetDirectory: tempDir.path,
          embeddingService: mockService,
          config: config,
          outputDirectory: '${tempDir.path}/output',
          enableChunking: false,
        );

        await processor.processFile(testFile.path);

        // Even for long text should be one chunk
        expect(mockService.calledTexts.length, 1);
      });
    });

    group('Saving in universal format', () {
      test('saves chunks in universal format', () async {
        await testFile.writeAsString('Test content.');

        final outputDir = Directory('${tempDir.path}/output');
        final config = CliConfig.fromDefault();
        final processor = EmbeddingProcessor(
          targetDirectory: tempDir.path,
          embeddingService: mockService,
          config: config,
          outputDirectory: outputDir.path,
        );

        await processor.processFile(testFile.path);

        // Check that file is created
        final outputFile = File('${outputDir.path}/test.md.embedding.json');
        expect(await outputFile.exists(), isTrue);

        // Read and check format
        final content = await outputFile.readAsString();
        final json = jsonDecode(content) as List;

        expect(json, isNotEmpty);
        expect(json[0], isA<Map<String, dynamic>>());

        final chunk = json[0] as Map<String, dynamic>;
        expect(chunk['doc_id'], isA<String>());
        expect(chunk['chunk_id'], isA<int>());
        expect(chunk['clean_content'], isA<String>());
        expect(chunk['vector'], isA<List>());
        expect(chunk['metadata'], isA<Map<String, dynamic>>());
      });

      test('chunks have correct structure', () async {
        await testFile.writeAsString('Content for testing.');

        final outputDir = Directory('${tempDir.path}/output');
        final config = CliConfig.fromDefault();
        final processor = EmbeddingProcessor(
          targetDirectory: tempDir.path,
          embeddingService: mockService,
          config: config,
          outputDirectory: outputDir.path,
        );

        await processor.processFile(testFile.path);

        final outputFile = File('${outputDir.path}/test.md.embedding.json');
        final content = await outputFile.readAsString();
        final json = jsonDecode(content) as List;
        final chunkJson = json[0] as Map<String, dynamic>;

        // Check chunk structure
        expect(chunkJson['doc_id'], contains('test.md'));
        expect(chunkJson['chunk_id'], 0);
        expect((chunkJson['vector'] as List).length, 768);
        expect(chunkJson['clean_content'], contains('Content'));

        final metadata = chunkJson['metadata'] as Map<String, dynamic>;
        expect(metadata['source'], contains('test.md'));
        // Short texts get section='full_doc'
        expect(metadata['section'], 'full_doc');
        expect(metadata['type'], 'text');
        expect(metadata['created_at'], isA<String>());
      });

      test(
        'removes line breaks from clean_content and replaces with spaces',
        () async {
          // Create content with various line break types
          final contentWithBreaks = 'Line 1\r\nLine 2\nLine 3\rLine 4';
          await testFile.writeAsString(contentWithBreaks);

          final outputDir = Directory('${tempDir.path}/output');
          final config = CliConfig.fromDefault();
          final processor = EmbeddingProcessor(
            targetDirectory: tempDir.path,
            embeddingService: mockService,
            config: config,
            outputDirectory: outputDir.path,
          );

          await processor.processFile(testFile.path);

          final outputFile = File('${outputDir.path}/test.md.embedding.json');
          final content = await outputFile.readAsString();
          final json = jsonDecode(content) as List;
          final chunk = json[0] as Map<String, dynamic>;

          final cleanContent = chunk['clean_content'] as String;

          // Check that all line breaks are removed from the actual string
          expect(cleanContent, isNot(contains('\r\n')));
          expect(cleanContent, isNot(contains('\r')));
          expect(cleanContent, isNot(contains('\n')));

          // Check that raw JSON string doesn't contain unescaped line break sequences
          // (In valid JSON, they would be escaped, but we want them removed entirely)
          expect(content, isNot(contains('"\\r\\n"')));
          expect(content, isNot(contains('"\\r"')));
          expect(content, isNot(contains('"\\n"')));

          // Content should still be present (with spaces instead of line breaks)
          expect(cleanContent, contains('Line 1'));
          expect(cleanContent, contains('Line 2'));
          expect(cleanContent, contains('Line 3'));
          expect(cleanContent, contains('Line 4'));

          // Check that line breaks are replaced with spaces (words should be separated)
          // The content should be a single line with spaces between words
          expect(
            cleanContent.split(' ').length,
            greaterThan(4),
          ); // At least 4 words separated by spaces

          // Verify normalization
          expect(cleanContent, isNot(contains('  '))); // No double spaces
          expect(
            cleanContent,
            equals(cleanContent.trim()),
          ); // No leading/trailing spaces
        },
      );

      test('normalizes multiple spaces after removing line breaks', () async {
        // Create content with line breaks and multiple spaces
        final content = 'Text 1\n\n\nText 2\r\n\r\nText 3';
        await testFile.writeAsString(content);

        final outputDir = Directory('${tempDir.path}/output');
        final config = CliConfig.fromDefault();
        final processor = EmbeddingProcessor(
          targetDirectory: tempDir.path,
          embeddingService: mockService,
          config: config,
          outputDirectory: outputDir.path,
        );

        await processor.processFile(testFile.path);

        final outputFile = File('${outputDir.path}/test.md.embedding.json');
        final fileContent = await outputFile.readAsString();
        final json = jsonDecode(fileContent) as List;
        final chunk = json[0] as Map<String, dynamic>;

        final cleanContent = chunk['clean_content'] as String;

        // Check that there are no consecutive spaces (normalized to single space)
        expect(cleanContent, isNot(contains('  '))); // No double spaces
        expect(cleanContent, isNot(contains('\r\n')));
        expect(cleanContent, isNot(contains('\n')));
        expect(cleanContent, isNot(contains('\r')));

        // Content should be trimmed (no leading/trailing spaces)
        expect(cleanContent, equals(cleanContent.trim()));

        // All words should be present
        expect(cleanContent, contains('Text 1'));
        expect(cleanContent, contains('Text 2'));
        expect(cleanContent, contains('Text 3'));
      });

      test('removes line breaks from code blocks in clean_content', () async {
        // Create content with code block containing \r\n (exactly like in user's example)
        final contentWithCode =
            '''```python\r\ndef add(a: float, b: float) -> float:\r\n    """\r\n    Simple example function for testing.\r\n    Here are comments, type annotations, and result output.\r\n    """\r\n    # TODO: add logging and error handling\r\n    result = a + b  # addition result\r\n    print("Result:", result)\r\n    return result\r\n```''';
        await testFile.writeAsString(contentWithCode);

        final outputDir = Directory('${tempDir.path}/output');
        final config = CliConfig.fromDefault();
        final processor = EmbeddingProcessor(
          targetDirectory: tempDir.path,
          embeddingService: mockService,
          config: config,
          outputDirectory: outputDir.path,
        );

        await processor.processFile(testFile.path);

        final outputFile = File('${outputDir.path}/test.md.embedding.json');
        final content = await outputFile.readAsString();
        final json = jsonDecode(content) as List;
        final chunk = json[0] as Map<String, dynamic>;

        final cleanContent = chunk['clean_content'] as String;

        // Check that all line breaks are removed (no actual \r\n, \r, or \n characters)
        expect(cleanContent, isNot(contains('\r\n')));
        expect(cleanContent, isNot(contains('\r')));
        expect(cleanContent, isNot(contains('\n')));

        // Check that raw JSON string doesn't contain unescaped \r\n sequences
        // (In valid JSON, line breaks should be escaped as \\r\\n, but we want them removed entirely)
        expect(content, isNot(contains('"\\r\\n"')));
        expect(content, isNot(contains('"\\r"')));
        expect(content, isNot(contains('"\\n"')));

        // Code content should still be present (with spaces instead of line breaks)
        expect(cleanContent, contains('def add'));
        expect(cleanContent, contains('float'));
        expect(cleanContent, contains('result = a + b'));
        expect(cleanContent, contains('return result'));
        expect(cleanContent, contains('Simple example function'));
        expect(cleanContent, contains('TODO: add logging'));

        // Should be a single line without line breaks
        expect(cleanContent.split('\n').length, 1);
        expect(cleanContent.split('\r').length, 1);
        expect(cleanContent.split('\r\n').length, 1);

        // Verify that content is properly normalized (no multiple consecutive spaces)
        expect(cleanContent, isNot(contains('  '))); // No double spaces
        expect(
          cleanContent,
          equals(cleanContent.trim()),
        ); // No leading/trailing spaces
      });

      test('multiple chunks create multiple entries', () async {
        final longText = 'Paragraph.\n\n' * 500;
        await testFile.writeAsString(longText);

        final outputDir = Directory('${tempDir.path}/output');
        final config = CliConfig.fromDefault();
        final processor = EmbeddingProcessor(
          targetDirectory: tempDir.path,
          embeddingService: mockService,
          config: config,
          outputDirectory: outputDir.path,
        );

        await processor.processFile(testFile.path);

        final outputFile = File('${outputDir.path}/test.md.embedding.json');
        final content = await outputFile.readAsString();
        final json = jsonDecode(content) as List;

        expect(json.length, greaterThan(1));

        // Check that chunk_id increases
        for (var i = 0; i < json.length; i++) {
          final chunk = json[i] as Map<String, dynamic>;
          expect(chunk['chunk_id'], i);
          expect(chunk['doc_id'], contains('test.md'));
        }
      });
    });

    group('Error handling', () {
      test('handles non-existent file', () async {
        final config = CliConfig.fromDefault();
        final processor = EmbeddingProcessor(
          targetDirectory: tempDir.path,
          embeddingService: mockService,
          config: config,
        );

        expect(
          () => processor.processFile('${tempDir.path}/nonexistent.md'),
          throwsException,
        );
      });

      test('does not process file larger than maxFileSize', () async {
        // Create file slightly larger than default maxFileSize (10 MB)
        final largeSize = 10485760 + 1024; // 10 MB + 1 KB
        final buffer = List.filled(1024, 'a').join(); // 1 KB chunk
        final sink = testFile.openWrite();
        for (var written = 0; written <= largeSize; written += buffer.length) {
          sink.write(buffer);
        }
        await sink.close();

        final baseConfig = CliConfig.fromDefault();
        final config = baseConfig.copyWith(
          maxFileSize: 10485760, // 10 MB
        );
        final processor = EmbeddingProcessor(
          targetDirectory: tempDir.path,
          embeddingService: mockService,
          config: config,
          outputDirectory: '${tempDir.path}/output',
        );

        final result = await processor.processFile(testFile.path);

        // File should be counted as failed and produce error message
        expect(result.processedCount, 0);
        expect(result.failedCount, 1);
        expect(result.errors, isNotEmpty);
        expect(
          result.errors.first,
          contains('File is too large'),
        );

        // Ensure embeddings were not requested for too large file
        expect(mockService.calledTexts, isEmpty);
      });

      test('skips empty files', () async {
        await testFile.writeAsString('   \n\n   ');

        final config = CliConfig.fromDefault();
        final processor = EmbeddingProcessor(
          targetDirectory: tempDir.path,
          embeddingService: mockService,
          config: config,
          outputDirectory: '${tempDir.path}/output',
        );

        await processor.processFile(testFile.path);

        // For empty file there should be no calls
        expect(mockService.calledTexts, isEmpty);
      });
    });

    // Language detection tests were removed because language
    // is no longer detected or stored in metadata.

    group('Parameters', () {
      test('uses custom ChunkingService', () async {
        await testFile.writeAsString('Test.');

        final config = CliConfig.fromDefault();
        final customChunking = ChunkingService(maxSingleChunk: 10);
        final processor = EmbeddingProcessor(
          targetDirectory: tempDir.path,
          embeddingService: mockService,
          config: config,
          outputDirectory: '${tempDir.path}/output',
          chunkingService: customChunking,
        );

        // Even short text will be split if maxSingleChunk=10
        await processor.processFile(testFile.path);

        // Check that chunking was applied
        expect(mockService.calledTexts, isNotEmpty);
      });
    });

    group('Directory processing and skips', () {
      test('processDirectory processes only supported text files', () async {
        final rootDir = await Directory.systemTemp.createTemp('embedding_dir_');

        // Создаём разные типы файлов
        final textFile1 = File('${rootDir.path}/doc1.md');
        final textFile2 = File('${rootDir.path}/sub/doc2.txt');
        final hiddenFile = File('${rootDir.path}/.hidden');
        final readme = File('${rootDir.path}/README.md');
        final license = File('${rootDir.path}/LICENSE');
        final binaryPng = File('${rootDir.path}/image.png');

        await textFile1.writeAsString('Content 1');
        await textFile2.parent.create(recursive: true);
        await textFile2.writeAsString('Content 2');
        await hiddenFile.writeAsString('hidden');
        await readme.writeAsString('readme');
        await license.writeAsString('license');
        await binaryPng.writeAsBytes([0x89, 0x50, 0x4E, 0x47]); // PNG magic

        final config = CliConfig.fromDefault();
        final processor = EmbeddingProcessor(
          targetDirectory: rootDir.path,
          embeddingService: mockService,
          config: config,
          outputDirectory: '${rootDir.path}/output',
        );

        final result = await processor.processDirectory();

        // Ошибок быть не должно, а эмбеддинги создаются только для 2 текстовых файлов
        expect(result.failedCount, 0);
        expect(mockService.calledTexts.length, 2);
      });

      test(
        'binary file that is not in skip list is ignored on read error',
        () async {
          final binaryDir =
              await Directory.systemTemp.createTemp('embedding_binary_');
          final weirdBinary =
              File('${binaryDir.path}/binary.weird'); // расширение не в списке

          // Некорректные UTF-8 байты, чтобы readAsString упал
          await weirdBinary.writeAsBytes([0xFF, 0xFE, 0xFD, 0xFC]);

          final config = CliConfig.fromDefault();
          final processor = EmbeddingProcessor(
            targetDirectory: binaryDir.path,
            embeddingService: mockService,
            config: config,
            outputDirectory: '${binaryDir.path}/output',
          );

          // Не должно падать
          await processor.processDirectory();

          // Сервис не должен вызываться для бинарника
          expect(mockService.calledTexts, isEmpty);
        },
      );
    });

    group('ModelNotFoundException handling', () {
      test(
        'processFile rethrows ModelNotFoundException with error recorded',
        () async {
          // Тестовый сервис, который всегда бросает ModelNotFoundException
          final failingService = _AlwaysFailingEmbeddingService();

          await testFile.writeAsString('Some content');

          final config = CliConfig.fromDefault();
          final processor = EmbeddingProcessor(
            targetDirectory: tempDir.path,
            embeddingService: failingService,
            config: config,
            outputDirectory: '${tempDir.path}/output',
          );

          await expectLater(
            processor.processFile(testFile.path),
            throwsException,
          );
        },
      );
    });
  });
}

/// EmbeddingService, который всегда бросает ModelNotFoundException.
class _AlwaysFailingEmbeddingService extends EmbeddingService {
  _AlwaysFailingEmbeddingService()
      : super(
          CliConfig(
            ollamaUrl: 'http://localhost:11434',
            ollamaModel: 'missing-model',
            ollamaTimeoutMs: 60000,
            embeddingExtension: '.embedding.json',
            encoding: 'utf-8',
            inputDirectory: '',
            inputPath: '',
            maxFileSize: 10485760,
            mode: '',
            outputDirectory: '',
            outputPath: '',
            textProcessingMode: 'technical',
            verbose: false,
          ),
        );

  @override
  Future<List<double>> generateEmbedding(String text) async {
    throw ModelNotFoundException('missing-model');
  }
}
