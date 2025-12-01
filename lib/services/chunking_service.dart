/// Service for splitting text into chunks for embedding
library;

/// Constants for chunking
class ChunkingConstants {
  /// Maximum chunk size in characters (approximately 300-500 words)
  static const int maxChars = 1500;

  /// Overlap size between chunks in characters (~10-15%)
  static const int overlapChars = 200;

  /// Maximum text length for a single chunk (if less - don't chunk)
  static const int maxSingleChunk = 3000;
}

/// Text chunk model
class TextChunk {
  TextChunk({
    required this.content,
    required this.chunkId,
    required this.section,
    required this.type,
  });

  /// Chunk content
  final String content;

  /// Sequential chunk number in document (0, 1, 2, ...)
  final int chunkId;

  /// Logical section name (intro, urls, lists, code, full_doc, auto)
  final String section;

  /// Chunk type: "text" or "code"
  final String type;
}

/// Service for splitting text into chunks
class ChunkingService {
  ChunkingService({
    this.maxChars = ChunkingConstants.maxChars,
    this.overlapChars = ChunkingConstants.overlapChars,
    this.maxSingleChunk = ChunkingConstants.maxSingleChunk,
  });

  /// Maximum chunk size in characters
  final int maxChars;

  /// Overlap size between chunks in characters
  final int overlapChars;

  /// Maximum text length for a single chunk
  final int maxSingleChunk;

  /// Splits text into chunks according to rules from AGENT_GUIDE.md
  List<TextChunk> chunkText(String text) {
    if (text.trim().isEmpty) {
      return [];
    }

    // If text is short - one chunk
    if (text.length <= maxSingleChunk) {
      return [
        TextChunk(
          content: text.trim(),
          chunkId: 0,
          section: 'full_doc',
          type: _detectType(text),
        ),
      ];
    }

    // Split text into sections: regular text and code blocks
    final sections = _splitIntoSections(text);
    final chunks = <TextChunk>[];
    int chunkId = 0;

    for (final section in sections) {
      if (section.isCode) {
        // Code block - separate chunk
        // IMPORTANT: For code blocks, only trim leading/trailing whitespace
        // but preserve all line breaks and formatting inside the code block
        final codeContent = section.content;
        // Remove only leading and trailing whitespace/newlines, but preserve internal formatting
        final trimmed = codeContent.trim();
        chunks.add(
          TextChunk(
            content: trimmed,
            chunkId: chunkId++,
            section: _detectSection(section.content),
            type: 'code',
          ),
        );
      } else {
        // Text sections - chunk according to rules
        final textChunks = _chunkTextSection(section.content);
        for (final chunk in textChunks) {
          chunks.add(
            TextChunk(
              content: chunk.trim(),
              chunkId: chunkId++,
              section: _detectSection(chunk),
              type: 'text',
            ),
          );
        }
      }
    }

    return chunks;
  }

  /// Splits text into sections: regular text and code blocks
  List<_TextSection> _splitIntoSections(String text) {
    final sections = <_TextSection>[];
    final codeBlockPattern = RegExp(r'```[\s\S]*?```', multiLine: true);
    int lastEnd = 0;

    for (final match in codeBlockPattern.allMatches(text)) {
      // Text before code block
      if (match.start > lastEnd) {
        final textContent = text.substring(lastEnd, match.start);
        if (textContent.trim().isNotEmpty) {
          sections.add(_TextSection(content: textContent, isCode: false));
        }
      }

      // Code block
      sections.add(_TextSection(content: match.group(0)!, isCode: true));

      lastEnd = match.end;
    }

    // Text after last code block
    if (lastEnd < text.length) {
      final textContent = text.substring(lastEnd);
      if (textContent.trim().isNotEmpty) {
        sections.add(_TextSection(content: textContent, isCode: false));
      }
    }

    // If there were no code blocks - entire text as one section
    if (sections.isEmpty) {
      sections.add(_TextSection(content: text, isCode: false));
    }

    return sections;
  }

  /// Chunks text section according to rules
  /// Priority: paragraphs/headers/lists -> sentences -> word boundaries
  /// Never cuts inside words or markdown constructs
  List<String> _chunkTextSection(String text) {
    // Step 1: Split by paragraphs, headers, and lists (natural boundaries)
    final paragraphs = _splitByNaturalBoundaries(text);
    final chunks = <String>[];
    String current = '';

    for (final para in paragraphs) {
      final trimmedPara = para.trim();
      if (trimmedPara.isEmpty) continue;

      // Try to add paragraph to current chunk
      final candidate =
          current.isEmpty ? trimmedPara : '$current\n\n$trimmedPara';

      if (candidate.length <= maxChars) {
        // Fits in current chunk
        current = candidate;
      } else {
        // Paragraph is too long or adding it exceeds limit
        if (current.isNotEmpty) {
          // Save current chunk
          chunks.add(current.trim());

          // Create overlap from tail of current chunk (at word boundary)
          final tail = _getOverlapTail(current, overlapChars);
          current = tail.isNotEmpty ? '$tail\n\n$trimmedPara' : trimmedPara;
        } else {
          // Current is empty, but paragraph is too long - need to split it
          final splitParagraphs = _splitLongParagraph(trimmedPara);
          for (final splitPara in splitParagraphs) {
            if (current.isEmpty) {
              current = splitPara;
            } else {
              final candidate2 = '$current\n\n$splitPara';
              if (candidate2.length <= maxChars) {
                current = candidate2;
              } else {
                chunks.add(current.trim());
                final tail = _getOverlapTail(current, overlapChars);
                current = tail.isNotEmpty ? '$tail\n\n$splitPara' : splitPara;
              }
            }
          }
        }
      }
    }

    // Add last chunk
    if (current.trim().isNotEmpty) {
      chunks.add(current.trim());
    }

    return chunks;
  }

  /// Splits text by natural boundaries: paragraphs, headers, lists
  List<String> _splitByNaturalBoundaries(String text) {
    final boundaries = <String>[];

    // Split by double line breaks (paragraphs)
    final parts = text.split(RegExp(r'\n\n+'));

    for (final part in parts) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) continue;

      // Check if it's a header (starts with #)
      if (RegExp(r'^#+\s+', multiLine: true).hasMatch(trimmed)) {
        boundaries.add(trimmed);
        continue;
      }

      // Check if it's a list (starts with -, *, +, or number)
      if (RegExp(
        r'^\s*[-*+]\s|^\s*\d+\.\s',
        multiLine: true,
      ).hasMatch(trimmed)) {
        boundaries.add(trimmed);
        continue;
      }

      // Regular paragraph
      boundaries.add(trimmed);
    }

    return boundaries;
  }

  /// Splits a long paragraph by sentences, then by word boundaries
  List<String> _splitLongParagraph(String paragraph) {
    if (paragraph.length <= maxChars) {
      return [paragraph];
    }

    final chunks = <String>[];

    // Step 1: Try to split by sentences
    final sentences = _splitBySentences(paragraph);
    String current = '';

    for (final sentence in sentences) {
      final trimmedSentence = sentence.trim();
      if (trimmedSentence.isEmpty) continue;

      final candidate =
          current.isEmpty ? trimmedSentence : '$current $trimmedSentence';

      if (candidate.length <= maxChars) {
        current = candidate;
      } else {
        if (current.isNotEmpty) {
          chunks.add(current.trim());
        }

        // If single sentence is too long, split by word boundaries
        if (trimmedSentence.length > maxChars) {
          final wordChunks = _splitByWordBoundaries(trimmedSentence);
          chunks.addAll(wordChunks);
          current = '';
        } else {
          current = trimmedSentence;
        }
      }
    }

    if (current.trim().isNotEmpty) {
      chunks.add(current.trim());
    }

    return chunks;
  }

  /// Splits text by sentence boundaries (. ! ? followed by space or newline)
  List<String> _splitBySentences(String text) {
    // Pattern: sentence ending (. ! ?) followed by space, newline, or end of string
    final sentencePattern = RegExp(r'[.!?]+(?:\s+|\n|$)');
    final sentences = <String>[];
    int lastEnd = 0;

    for (final match in sentencePattern.allMatches(text)) {
      final sentence = text.substring(lastEnd, match.end).trim();
      if (sentence.isNotEmpty) {
        sentences.add(sentence);
      }
      lastEnd = match.end;
    }

    // Add remaining text if any
    if (lastEnd < text.length) {
      final remaining = text.substring(lastEnd).trim();
      if (remaining.isNotEmpty) {
        sentences.add(remaining);
      }
    }

    // If no sentences found, return whole text
    if (sentences.isEmpty) {
      return [text];
    }

    return sentences;
  }

  /// Splits long text by word boundaries (spaces)
  /// Never cuts inside words
  List<String> _splitByWordBoundaries(String text) {
    if (text.length <= maxChars) {
      return [text];
    }

    final chunks = <String>[];
    int start = 0;

    while (start < text.length) {
      final int end = start + maxChars;

      if (end >= text.length) {
        // Last chunk
        chunks.add(text.substring(start).trim());
        break;
      }

      // Find last space before limit (to avoid cutting words)
      final lastSpace = text.lastIndexOf(' ', end);
      final lastNewline = text.lastIndexOf('\n', end);

      // Use the later of space or newline
      int cutPoint = lastSpace > lastNewline ? lastSpace : lastNewline;

      // If no space/newline found, try to find next space (rare case)
      if (cutPoint <= start) {
        cutPoint = text.indexOf(' ', end);
        if (cutPoint == -1) {
          cutPoint = text.length;
        }
      }

      chunks.add(text.substring(start, cutPoint).trim());
      start = cutPoint + 1; // Skip the space/newline
    }

    return chunks;
  }

  /// Gets overlap tail from text, ensuring it doesn't cut lines or words
  /// Priority: preserve full lines, then word boundaries
  String _getOverlapTail(String text, int overlapSize) {
    if (text.length <= overlapSize) {
      return text;
    }

    final startPos = text.length - overlapSize;

    // Strategy 1: Find the last newline before startPos
    // This ensures we include complete lines in the overlap
    final lastNewlineBefore = text.lastIndexOf('\n', startPos);

    if (lastNewlineBefore != -1) {
      // Start from the beginning of the line after the last newline
      // This ensures the entire line is included
      final lineStart = lastNewlineBefore + 1;
      return text.substring(lineStart).trim();
    }

    // Strategy 2: If no newline found, find the last space before startPos
    // This ensures we don't cut words
    final lastSpaceBefore = text.lastIndexOf(' ', startPos);

    if (lastSpaceBefore != -1 && lastSpaceBefore > 0) {
      // Start from after the space to include the complete word
      return text.substring(lastSpaceBefore + 1).trim();
    }

    // Strategy 3: If no space found, find the first space/newline after startPos
    // This is a fallback to avoid cutting words
    final firstSpace = text.indexOf(' ', startPos);
    final firstNewline = text.indexOf('\n', startPos);

    // If there are no separators after startPos, just take the tail
    if (firstSpace == -1 && firstNewline == -1) {
      return text.substring(startPos).trim();
    }

    int cutPoint = text.length;
    if (firstSpace != -1 && firstNewline != -1) {
      cutPoint = firstSpace < firstNewline ? firstSpace : firstNewline;
    } else if (firstSpace != -1) {
      cutPoint = firstSpace;
    } else if (firstNewline != -1) {
      cutPoint = firstNewline;
    }

    // Fallback: if cutPoint is out of safe range, return simple tail
    if (cutPoint <= startPos || cutPoint >= text.length) {
      return text.substring(startPos).trim();
    }

    return text.substring(cutPoint + 1).trim(); // Skip the space/newline
  }

  /// Determines chunk type: "text" or "code"
  String _detectType(String content) {
    // If contains fenced code blocks - it's code
    if (RegExp(r'```[\s\S]*?```', multiLine: true).hasMatch(content)) {
      return 'code';
    }
    return 'text';
  }

  /// Determines chunk section by content
  String _detectSection(String content) {
    final lower = content.toLowerCase();

    // Check for specific patterns
    if (lower.contains('introduction') || lower.contains('welcome')) {
      return 'intro';
    }

    if (RegExp(r'\[url\]|http|www\.', caseSensitive: false).hasMatch(content)) {
      return 'urls';
    }

    if (RegExp(r'^\s*[-*+]\s|^\s*\d+\.\s', multiLine: true).hasMatch(content)) {
      return 'lists';
    }

    if (RegExp(r'```[\s\S]*?```', multiLine: true).hasMatch(content)) {
      return 'code';
    }

    return 'auto';
  }
}

/// Internal class for representing text section
class _TextSection {
  _TextSection({required this.content, required this.isCode});

  final String content;
  final bool isCode;
}
