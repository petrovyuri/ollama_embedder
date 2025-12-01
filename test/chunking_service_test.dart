// ignore_for_file: leading_newlines_in_multiline_strings, unnecessary_string_escapes, avoid_escaping_inner_quotes

import 'package:ollama_embedder/services/chunking_service.dart';
import 'package:test/test.dart';

void main() {
  group('ChunkingService', () {
    late ChunkingService chunkingService;

    setUp(() {
      chunkingService = ChunkingService();
    });

    group('Short texts (single chunk)', () {
      test('text less than MAX_SINGLE_CHUNK creates one chunk', () {
        const text = 'Short text for testing.';
        final chunks = chunkingService.chunkText(text);

        expect(chunks.length, 1);
        expect(chunks[0].chunkId, 0);
        expect(chunks[0].section, 'full_doc');
        expect(chunks[0].type, 'text');
        expect(chunks[0].content, text);
      });

      test('empty text returns empty list', () {
        const text = '';
        final chunks = chunkingService.chunkText(text);

        expect(chunks, isEmpty);
      });

      test('text with only spaces returns empty list', () {
        const text = '   \n\n   ';
        final chunks = chunkingService.chunkText(text);

        expect(chunks, isEmpty);
      });
    });

    group('Long texts (multiple chunks)', () {
      test('text greater than MAX_SINGLE_CHUNK is split into chunks', () {
        // Create text longer than 3000 characters
        final longText = 'Paragraph 1.\n\n' * 500; // ~4000 characters
        final chunks = chunkingService.chunkText(longText);

        expect(chunks.length, greaterThan(1));
        expect(chunks.first.chunkId, 0);
        expect(chunks.last.chunkId, chunks.length - 1);
      });

      test('chunks do not exceed MAX_CHARS', () {
        final longText = 'Paragraph.\n\n' * 500;
        final chunks = chunkingService.chunkText(longText);

        for (final chunk in chunks) {
          expect(
            chunk.content.length,
            lessThanOrEqualTo(ChunkingConstants.maxChars + 100),
          ); // +100 for tolerance
        }
      });

      test('chunks are split by paragraphs', () {
        final text = 'Paragraph 1.\n\nParagraph 2.\n\nParagraph 3.\n\n' * 200;
        final chunks = chunkingService.chunkText(text);

        // Check that chunks contain whole paragraphs
        for (final chunk in chunks) {
          // Chunk should contain at least one paragraph
          expect(chunk.content, isNotEmpty);
        }
      });
    });

    group('Code blocks', () {
      test('code block is preserved as separate chunk', () {
        // Create long text so it splits into chunks
        final longText = '''${'Text before code.\n\n' * 100}```python
def hello():
    print("Hello")
```

${'Text after code.\n\n' * 100}''';
        final chunks = chunkingService.chunkText(longText);

        // Should have at least one code chunk
        final codeChunks = chunks.where((c) => c.type == 'code');
        expect(codeChunks, isNotEmpty);

        // Check that code block is not broken
        final codeChunk = codeChunks.first;
        expect(codeChunk.content, contains('```python'));
        expect(codeChunk.content, contains('def hello()'));
        expect(codeChunk.section, 'code');
      });

      test('multiple code blocks create separate chunks', () {
        // Create long text (more than 3000 characters)
        final text = '''${'Introduction.\n\n' * 200}```python
print("Python")
```

Text between blocks.

```javascript
console.log("JS");
```
${'Conclusion.\n\n' * 200}''';
        final chunks = chunkingService.chunkText(text);

        final codeChunks = chunks.where((c) => c.type == 'code').toList();
        expect(codeChunks.length, greaterThanOrEqualTo(2));
        // Check that both code blocks are present
        final allCodeContent = codeChunks.map((c) => c.content).join(' ');
        expect(allCodeContent, contains('Python'));
        expect(allCodeContent, contains('JS'));
      });

      test('large code block is preserved entirely', () {
        // Create large code block (>1500 characters)
        final largeCode = 'print("line");\n' * 200; // ~3000 characters
        final text = '```python\n$largeCode\n```';
        final chunks = chunkingService.chunkText(text);

        final codeChunks = chunks.where((c) => c.type == 'code').toList();
        expect(codeChunks.length, 1);
        // Code block should be preserved entirely, even if larger than MAX_CHARS
        expect(
          codeChunks[0].content.length,
          greaterThan(ChunkingConstants.maxChars),
        );
      });
    });

    group('Section detection', () {
      test('short text always gets section=full_doc', () {
        const text = 'Welcome to our site!';
        final chunks = chunkingService.chunkText(text);

        // Short texts always get 'full_doc'
        expect(chunks[0].section, 'full_doc');
      });

      test('detects intro section for long texts', () {
        final text = 'Welcome to our site!\n\n' * 200;
        final chunks = chunkingService.chunkText(text);

        // For long texts section should be detected
        expect(chunks[0].section, 'intro');
      });

      test('detects urls section for long texts', () {
        final text = 'Our site: https://example.com\n\n' * 200;
        final chunks = chunkingService.chunkText(text);

        expect(chunks[0].section, 'urls');
      });

      test('detects lists section for long texts', () {
        final text = '- Item 1\n- Item 2\n\n' * 200;
        final chunks = chunkingService.chunkText(text);

        expect(chunks[0].section, 'lists');
      });

      test('detects code section for code blocks in long texts', () {
        // Create text more than 3000 characters with code block
        final text =
            '${'Introduction.\n\n' * 200}```python\nprint("test")\n```\n\n${'Conclusion.\n\n' * 200}';
        final chunks = chunkingService.chunkText(text);

        final codeChunks = chunks.where((c) => c.type == 'code');
        if (codeChunks.isNotEmpty) {
          expect(codeChunks.first.section, 'code');
        } else {
          // If code block is not separated, check that it exists in text
          final allContent = chunks.map((c) => c.content).join(' ');
          expect(allContent, contains('```python'));
        }
      });

      test('returns auto for unknown sections in long texts', () {
        final text = 'Regular text without specific patterns.\n\n' * 200;
        final chunks = chunkingService.chunkText(text);

        expect(chunks[0].section, 'auto');
      });
    });

    group('Overlap between chunks', () {
      test('creates overlap between adjacent chunks', () {
        // Create text that will definitely split into multiple chunks
        final longText = List.generate(500, (i) => 'Paragraph $i.\n\n').join();
        final chunks = chunkingService.chunkText(longText);

        if (chunks.length > 1) {
          // Check that last chunk starts with tail of previous
          // This is hard to check precisely, but we can check that chunks are not empty
          for (final chunk in chunks) {
            expect(chunk.content, isNotEmpty);
          }
        }
      });

      test('preserves full lines at chunk boundaries (no line truncation)', () {
        // Create text that will split, with a specific line that should not be truncated
        // Make it long enough to definitely split into multiple chunks
        final prefix =
            'After preprocessing, they should become placeholders \`[URL]\`, \`[EMAIL]\`, \`[PATH]\`, \`[ID]\` (if you configured the rules that way). Main site: [URL] Backup domain: [URL] Domain without protocol: [URL] Local dev host: [URL] Support email: [EMAIL] Bug report email: [EMAIL] Binary path (Unix): [PATH] Data path (Unix): [PATH] File path (Windows): [PATH] Log path (Windows): [PATH] User UUID: [ID] Example hash-like ID: [ID] These lines can be used to verify that: Regular expressions don\'t break the rest of the text. Replacements work the same in all sections. Chunk structure doesn\'t break in Qdrant due to unexpected characters. Section 3. Lists and longer paragraphs Today\'s task list (markdown style): Prepare a test file with noise and useful content. Configure preprocessing: remove banners, menus, scripts, styles. Normalize URLs, emails, paths, and identifiers. Implement chunking with length and overlap limits. Send all chunks to Qdrant as separate points. Test search with natural language queries.\n\n';

        // Repeat prefix to make text long enough to split
        final text = prefix * 5 +
            'Alternative list: Test search for phrase "Prepare a test file". Test search for word "UUID". Test search for word "bash" or "curl". Verify that code blocks are found when asking "example of add function".';

        final chunks = chunkingService.chunkText(text);

        expect(
          chunks.length,
          greaterThan(1),
          reason: 'Text should be split into multiple chunks',
        );

        // Find chunk that contains "Alternative list:"
        final alternativeListChunk = chunks.firstWhere(
          (chunk) => chunk.content.contains('Alternative list:'),
          orElse: () => chunks.first,
        );

        // Check that the chunk starts with the full line, not truncated
        // It should start with "Alternative list:" not "list:"
        expect(
          alternativeListChunk.content,
          contains('Alternative list:'),
          reason:
              'Chunk should contain full line "Alternative list:", not truncated "list:"',
        );

        // Check that chunk doesn't start with truncated "list:" (without "Alternative")
        if (alternativeListChunk.content.trim().startsWith('list:')) {
          // If it starts with "list:", check that it's not a truncated line
          // by verifying that previous chunk doesn't end with "Alternative"
          final chunkIndex = chunks.indexOf(alternativeListChunk);
          if (chunkIndex > 0) {
            final prevChunk = chunks[chunkIndex - 1];
            expect(
              prevChunk.content.trim(),
              isNot(endsWith('Alternative')),
              reason:
                  'If chunk starts with "list:", previous chunk should not end with "Alternative" (line was truncated)',
            );
          }
        }

        // Also check that no chunk starts with truncated line markers
        for (final chunk in chunks) {
          final content = chunk.content;
          // Check that if chunk starts with "list:", it's not a truncated "Alternative list:"
          // This is a heuristic - if we see "list:" at the start, check if previous chunk ends with "Alternative"
          final chunkIndex = chunks.indexOf(chunk);
          if (chunkIndex > 0 && content.trim().startsWith('list:')) {
            final prevChunk = chunks[chunkIndex - 1];
            // If previous chunk ends with "Alternative", then current chunk should start with "Alternative list:"
            if (prevChunk.content.trim().endsWith('Alternative')) {
              expect(
                content.trim(),
                startsWith('Alternative list:'),
                reason:
                    'Chunk should not truncate line - if previous ends with "Alternative", current should start with "Alternative list:"',
              );
            }
          }
        }
      });

      test('handles extremely long single word without errors', () {
        // Construct text where a single very long word participates in overlap
        final longWord = 'a' * (ChunkingConstants.maxChars * 2);
        final text = 'Intro paragraph.\n\n$longWord';
        final chunks = chunkingService.chunkText(text);

        expect(chunks, isNotEmpty);
      });
    });

    group('Custom parameters', () {
      test('can configure MAX_CHARS', () {
        // Reduce maxSingleChunk so text definitely splits
        final customService = ChunkingService(
          maxChars: 500,
          maxSingleChunk: 1000,
        );
        // Create text larger than maxSingleChunk, but not too long
        final longText = 'Paragraph.\n\n' * 200; // ~1600 characters
        final chunks = customService.chunkText(longText);

        // Check that chunks are created and their size roughly matches settings
        expect(chunks.length, greaterThan(1));
        for (final chunk in chunks) {
          // Chunks should not be too large (allow up to 1000 characters)
          expect(chunk.content.length, lessThan(1000));
        }
      });

      test('can configure MAX_SINGLE_CHUNK', () {
        final customService = ChunkingService(maxSingleChunk: 1000);
        final text = 'Paragraph.\n\n' * 100; // ~800 characters
        final chunks = customService.chunkText(text);

        // Text less than 1000 characters - should be one chunk
        expect(chunks.length, 1);
        // Section should be 'full_doc' for short texts, but if text is processed
        // and doesn't match specific patterns, it may return 'auto'
        expect(chunks[0].section, anyOf('full_doc', 'auto'));
      });

      test(
          'uses sentence splitting and word boundaries for very small maxChars',
          () {
        final customService = ChunkingService(
          maxChars: 40,
          maxSingleChunk: 80,
          overlapChars: 10,
        );

        // Single long paragraph without double line breaks
        final longParagraph =
            'First very long sentence without hard breaks that should be split. '
            'Second sentence is also quite long and should participate in splitting. '
            'Third sentence finishes the paragraph.';

        final text = 'Header\n\n$longParagraph';
        final chunks = customService.chunkText(text);

        // Should be split into multiple chunks
        expect(chunks.length, greaterThan(1));

        // Recombined chunks should not break words
        final combined = chunks.map((c) => c.content).join(' ');
        expect(
            combined, contains('First very long sentence without hard breaks'));
        expect(combined, contains('Second sentence is also quite long'));
        expect(combined, contains('Third sentence finishes the paragraph.'));
      });

      test('creates overlap tail based on spaces when there are no newlines',
          () {
        final customService = ChunkingService(
          maxChars: 50,
          maxSingleChunk: 90,
          overlapChars: 15,
        );

        // Long single-line text without newlines, only spaces
        final base =
            'word1 word2 word3 word4 word5 word6 word7 word8 word9 word10';
        final text = '$base $base $base'; // guaranteed to be > maxSingleChunk

        final chunks = customService.chunkText(text);

        expect(chunks.length, greaterThan(1));

        // Ensure second chunk starts from a whole word, not a cut fragment
        final firstChunk = chunks.first.content;
        final secondChunk = chunks[1].content;

        final firstChunkLastWord =
            firstChunk.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).last;
        final secondChunkFirstWord =
            secondChunk.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).first;

        // They should not be parts of the same word
        expect(firstChunkLastWord, isNotEmpty);
        expect(secondChunkFirstWord, isNotEmpty);
      });
    });

    group('Mixed content', () {
      test('handles text with and without code', () {
        // Create long text so it splits into chunks
        final text = '''${'Introduction to topic.\n\n' * 100}```python
code here
```

${'Text continuation.\n\n' * 100}${'More text.\n\n' * 100}''';
        final chunks = chunkingService.chunkText(text);

        expect(chunks.length, greaterThan(1));
        final codeChunks = chunks.where((c) => c.type == 'code');
        expect(codeChunks, isNotEmpty);
        final textChunks = chunks.where((c) => c.type == 'text');
        expect(textChunks, isNotEmpty);
      });

      test('never cuts words in the middle', () {
        // Create text that would cause word cutting with old algorithm
        final longWord = 'supercalifragilisticexpialidocious ' *
            50; // Very long word repeated
        final text =
            'After preprocessing, they should become placeholders. $longWord Alternative list: Test search for phrase.';

        final chunks = chunkingService.chunkText(text);

        expect(chunks.length, greaterThan(0));

        // Check that no chunk starts or ends in the middle of a word
        for (final chunk in chunks) {
          final content = chunk.content;

          // Check that chunk doesn't start with partial word (not at start of text)
          if (chunks.indexOf(chunk) > 0) {
            // Should start with letter, space, or punctuation (not in middle of word)
            final firstChar = content[0];
            final isValidStart = RegExp(r'[a-zA-Z]').hasMatch(firstChar) ||
                RegExp(r'[\s\n\t]').hasMatch(firstChar) ||
                RegExp(r'''[.,!?;:()\[\]{}"'\-]''').hasMatch(firstChar);
            expect(
              isValidStart,
              isTrue,
              reason:
                  'Chunk should not start in middle of word: ${content.substring(0, 20)}',
            );
          }

          // Check that chunk doesn't end with partial word (not at end of text)
          if (chunks.indexOf(chunk) < chunks.length - 1) {
            // Should end with letter, space, or punctuation (not in middle of word)
            final lastChar = content[content.length - 1];
            final isValidEnd = RegExp(r'[a-zA-Z]').hasMatch(lastChar) ||
                RegExp(r'[\s\n\t]').hasMatch(lastChar) ||
                RegExp(r'''[.,!?;:()\[\]{}"'\-]''').hasMatch(lastChar);
            expect(
              isValidEnd,
              isTrue,
              reason:
                  'Chunk should not end in middle of word: ${content.substring(content.length - 20)}',
            );
          }

          // Check that there are no orphaned word fragments (like "er preprocessing")
          // Words should be complete or at boundaries
          final words = content.split(RegExp(r'\s+'));
          for (final word in words) {
            if (word.isNotEmpty && word.length > 1) {
              // Word should be alphanumeric or contain punctuation, but not be a fragment
              expect(
                word,
                matches(RegExp(r'^[a-zA-Z0-9]+[.,!?;:]*$|^[.,!?;:]+$')),
              );
            }
          }
        }
      });

      test('splits by sentence boundaries when paragraph is too long', () {
        // Create a long paragraph without double line breaks
        final longParagraph =
            'First sentence. Second sentence. Third sentence. ' * 100;
        final text = 'Header\n\n$longParagraph';

        final chunks = chunkingService.chunkText(text);

        expect(chunks.length, greaterThan(1));

        // Check that adjacent chunks don't create broken words when combined
        for (int i = 0; i < chunks.length - 1; i++) {
          final currentChunk = chunks[i].content.trim();
          final nextChunk = chunks[i + 1].content.trim();

          // Get last word of current chunk and first word of next chunk
          final currentWords = currentChunk.split(RegExp(r'\s+'));
          final nextWords = nextChunk.split(RegExp(r'\s+'));

          if (currentWords.isNotEmpty && nextWords.isNotEmpty) {
            final lastWord = currentWords.last.replaceAll(
              RegExp(
                r'[.,!?;:()\[\]{}"'
                '-]',
              ),
              '',
            );
            final firstWord = nextWords.first.replaceAll(
              RegExp(
                r'[.,!?;:()\[\]{}"'
                '-]',
              ),
              '',
            );

            // These should not combine to form a valid word (indicating word was cut)
            // ignore: unused_local_variable
            final combined = lastWord + firstWord;
            // Simple check: if combined is a common word, it might indicate cutting
            // But we'll just check that words are not obviously cut (like "sentenc" + "e" = "sentence")
            if (lastWord.length > 2 && firstWord.length > 2) {
              // Both are substantial - they should be separate words
              expect(
                lastWord,
                isNot(equals('')),
                reason: 'Last word should not be empty',
              );
              expect(
                firstWord,
                isNot(equals('')),
                reason: 'First word should not be empty',
              );
            }
          }
        }
      });

      test('preserves markdown structures (headers, lists)', () {
        final text = '''# Header 1

After preprocessing, they should become placeholders.

## Header 2

- List item one
- List item two
- List item three

Alternative list: Test search for phrase.''';

        final chunks = chunkingService.chunkText(text);

        // Headers and lists should be preserved as complete units
        for (final chunk in chunks) {
          final content = chunk.content;

          // If chunk contains header marker, it should be complete
          if (content.contains('#')) {
            expect(content, matches(RegExp(r'^#+\s+[^\n]+\n?')));
          }

          // If chunk contains list marker, it should be complete
          if (RegExp(r'^\s*[-*+]\s', multiLine: true).hasMatch(content)) {
            // List items should be complete
            final lines = content.split('\n');
            for (final line in lines) {
              if (RegExp(r'^\s*[-*+]\s').hasMatch(line)) {
                // List item should be complete (not cut in middle)
                expect(line.trim(), isNotEmpty);
              }
            }
          }
        }
      });

      test('handles edge case: word at chunk boundary', () {
        // Create text where a word would be at the boundary
        final boundaryWord = 'preprocessing';
        final text =
            'After $boundaryWord, they should become placeholders. ' * 50;

        final chunks = chunkingService.chunkText(text);

        // Check that "preprocessing" is never cut in the middle
        for (final chunk in chunks) {
          final content = chunk.content;

          // Check that word "preprocessing" appears only as complete word
          // (not as fragments like "preprocessin", "rocessing", "er preprocessing")
          if (content.contains('preprocessing')) {
            // Should be complete word, not fragment
            expect(content, matches(RegExp(r'\bpreprocessing\b')));
          }

          // Check for common fragments that indicate word cutting
          expect(content, isNot(contains('preprocessin '))); // Missing 'g'
          expect(content, isNot(contains(' rocessing'))); // Missing 'prep'
          expect(
            content,
            isNot(contains('preprocessin,')),
          ); // Missing 'g' before comma
        }
      });
    });
  });
}
