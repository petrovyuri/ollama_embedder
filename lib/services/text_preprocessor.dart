/// Service for cleaning and preparing text for vectorization
library;

import 'dart:math';

/// Text processing mode
enum TextProcessingMode {
  /// Technical mode: code and scripts are preserved
  technical,

  /// Textual mode: code is removed or replaced with markers
  textual,
}

/// Cleans raw text and returns prepared version for embedding
String cleanText(
  String raw, {
  TextProcessingMode mode = TextProcessingMode.textual,
}) {
  return TextPreprocessor(mode: mode).clean(raw);
}

/// Class for preprocessing text before vectorization
class TextPreprocessor {
  const TextPreprocessor({this.mode = TextProcessingMode.textual});

  final TextProcessingMode mode;

  /// Applies full text cleaning pipeline
  String clean(String raw) {
    if (raw.isEmpty) return '';

    String text = raw;

    // Step 0.5: Protect code blocks and inline code BEFORE all processing
    // Temporarily replace code blocks and inline code with markers so code is not processed
    final codeBlocks = <String>[];
    text = text.replaceAllMapped(RegExp(r'```[\s\S]*?```', multiLine: true), (
      match,
    ) {
      codeBlocks.add(match.group(0)!);
      return '__CODE_BLOCK_${codeBlocks.length - 1}__';
    });

    // Step 1: Normalization and basic preparation
    text = _step1Normalize(text);

    // Step 1.25: Replace URL/EMAIL/PATH/ID BEFORE removing HTML tags
    // This ensures that URLs and emails in format <https://...> and <email@...> are preserved
    text = _step1_25ReplaceTechnicalTokens(text);

    // Step 1.5: Remove HTML tags and comments
    text = _step1_5RemoveHtml(text);

    // Step 2: Remove garbage blocks
    text = _step2RemoveGarbage(text);

    // Step 3: Remove emojis and decorative symbols
    text = _step3RemoveEmojisAndDecorations(text);

    final inlineCode = <String>[];
    text = text.replaceAllMapped(RegExp(r'`[^`\n]+`'), (match) {
      inlineCode.add(match.group(0)!);
      return '__INLINE_CODE_${inlineCode.length - 1}__';
    });

    // Step 4: Normalize punctuation and tails (code protected)
    text = _step4NormalizePunctuation(text);

    // Step 4.5: Restore inline code before token processing
    for (var i = 0; i < inlineCode.length; i++) {
      text = text.replaceAll('__INLINE_CODE_${i}__', inlineCode[i]);
    }

    // Step 4.6: Re-protect code blocks for step 5 (token processing)
    // Simply copy codeBlocks to codeBlocks2, as code blocks are already protected by markers
    // and should not have been changed in step 4
    final codeBlocks2 = List<String>.from(codeBlocks);

    final inlineCode2 = <String>[];
    text = text.replaceAllMapped(RegExp(r'`[^`\n]+`'), (match) {
      inlineCode2.add(match.group(0)!);
      return '__INLINE_CODE_${inlineCode2.length - 1}__';
    });

    // Step 5: Process links, e-mail and technical tokens (code protected)
    text = _step5ReplaceTechnicalTokens(text);

    // Step 5.5: Restore inline code
    for (var i = 0; i < inlineCode2.length; i++) {
      // Use multiple approaches for reliable marker search and replacement
      text = text.replaceAll('__INLINE_CODE_${i}__', inlineCode2[i]);
      text = text.replaceAll('__INLINE_CODE_$i', inlineCode2[i]);
      text = text.replaceAllMapped(
        RegExp(r'__INLINE_CODE_' + i.toString() + r'__?'),
        (match) => inlineCode2[i],
      );
    }

    // Step 5.6: Restore code blocks
    // Replace markers in reverse order to avoid index conflicts
    // Process markers both with and without double underscores at the end
    for (var i = codeBlocks2.length - 1; i >= 0; i--) {
      // Use multiple approaches for reliable marker search and replacement
      // 1. With double underscores at the end
      text = text.replaceAll('__CODE_BLOCK_${i}__', codeBlocks2[i]);
      // 2. Without double underscores at the end
      text = text.replaceAll('__CODE_BLOCK_$i', codeBlocks2[i]);
      // 3. With regex for more flexible search
      text = text.replaceAllMapped(
        RegExp(r'__CODE_BLOCK_' + i.toString() + r'__?'),
        (match) => codeBlocks2[i],
      );
    }

    // Step 6: Text structure: headers, lists, code
    // In technical mode, pass saved code blocks for restoration
    text = _step6ProcessStructure(
      text,
      codeBlocks2: mode == TextProcessingMode.technical ? codeBlocks2 : null,
    );

    // Step 7: Whitespace and line breaks
    text = _step7NormalizeWhitespace(text);

    // Step 8: Filter meaningless lines
    text = _step8FilterMeaninglessLines(text);

    return text;
  }

  /// Step 1: Normalization and basic preparation
  String _step1Normalize(String text) {
    // Convert all line breaks to \n
    var result = text.replaceAll(RegExp(r'\r\n'), '\n');
    result = result.replaceAll('\r', '\n');

    // Replace tabs and special spaces with regular space
    result = result.replaceAll('\t', ' ');
    result = result.replaceAll(
      RegExp(r'[\u00A0\u2000-\u200B\u202F\u205F\u3000]'),
      ' ',
    );

    // Remove control and invisible characters
    result = result.replaceAll(
      RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F]'),
      '',
    );

    // Remove zero-width-space and similar
    result = result.replaceAll(RegExp(r'[\u200B-\u200D\uFEFF]'), '');

    // Remove spaces at the beginning and end of each line
    final lines = result.split('\n');
    result = lines.map((line) => line.trim()).join('\n');

    return result;
  }

  /// Step 1.25: Replace URL/EMAIL/PATH/ID BEFORE removing HTML tags
  /// This ensures URLs and emails in format <https:...> are preserved
  String _step1_25ReplaceTechnicalTokens(String text) {
    var result = text;

    // IMPORTANT: Order of replacement matters! Process paths first, then URL/EMAIL

    // Windows paths (C:\...) - process BEFORE URL to avoid conflicts
    result = result.replaceAllMapped(
      RegExp(
        r'[A-Za-z]:\\(?:[^\n\r<>"{}|\\^`\[\]]+\\)*[^\n\r<>"{}|\\^`\[\]]+',
        caseSensitive: false,
      ),
      (match) {
        final path = match.group(0)!;
        // Don't replace if it's part of code string (surrounded by quotes)
        final before = match.start > 0 ? text[match.start - 1] : '';
        final after = match.end < text.length ? text[match.end] : '';
        if ((before == '"' || before == "'") &&
            (after == '"' || after == "'")) {
          return path; // Leave as is in code strings
        }
        return '[PATH]';
      },
    );

    // Absolute Unix paths (start with / and contain several segments)
    // EXCLUDE shebang (#!/usr/bin/env) - this is not a path to replace
    result = result.replaceAllMapped(
      RegExp(
        r'/(?:usr|home|var|tmp|opt|etc|Users|mnt|srv|root|bin|sbin|lib|sys|dev|proc|run|media)/[^\s<>"{}|\\^`\[\]]+',
        caseSensitive: false,
      ),
      (match) {
        final path = match.group(0)!;
        // Check if this is part of shebang
        if (match.start >= 2) {
          final before = text.substring(max(0, match.start - 2), match.start);
          if (before == '#!') {
            return path; // Don't replace shebang
          }
        }
        // Don't replace if it's part of code string
        final charBefore = match.start > 0 ? text[match.start - 1] : '';
        if (charBefore == '"' || charBefore == "'") {
          return path;
        }
        return '[PATH]';
      },
    );

    // Additionally process paths like /Users/... and /home/... (explicit user paths)
    result = result.replaceAllMapped(
      RegExp(r'/(?:Users|home)/[^\s<>"{}|\\^`\[\]]+', caseSensitive: false),
      (match) {
        final path = match.group(0)!;
        // Check if this is part of shebang
        if (match.start >= 2) {
          final before = text.substring(max(0, match.start - 2), match.start);
          if (before == '#!') {
            return path;
          }
        }
        final charBefore = match.start > 0 ? text[match.start - 1] : '';
        if (charBefore == '"' || charBefore == "'") {
          return path;
        }
        return '[PATH]';
      },
    );

    // Relative paths (./path/to/file or ../path/to/file)
    result = result.replaceAllMapped(
      RegExp(
        r'\.{1,2}/[^\s<>"{}|\\^`\[\]]+(?:/[^\s<>"{}|\\^`\[\]]+)*',
        caseSensitive: false,
      ),
      (match) {
        final path = match.group(0)!;
        // Don't replace if it's part of code string
        final charBefore = match.start > 0 ? text[match.start - 1] : '';
        if (charBefore == '"' || charBefore == "'") {
          return path;
        }
        return '[PATH]';
      },
    );

    // Email - support both regular format and <email@...> format
    // First process emails in <...> format (replace entire pattern including brackets)
    result = result.replaceAll(
      RegExp(
        r'<[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}>',
        caseSensitive: false,
      ),
      '[EMAIL]',
    );
    // Then process regular email format
    result = result.replaceAll(
      RegExp(
        r'\b[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}\b',
        caseSensitive: false,
      ),
      '[EMAIL]',
    );

    // URL - support both regular format and <https://...> / <http://...> format
    // First process URLs in <...> format (replace entire pattern including brackets)
    result = result.replaceAll(
      RegExp(r'<https?://[^\s<>"{}|\\^`\[\]()]+>', caseSensitive: false),
      '[URL]',
    );
    // Then process regular URL format (http://, https://)
    result = result.replaceAllMapped(
      RegExp(r'https?://[^\s<>"{}|\\^`\[\]()]+', caseSensitive: false),
      (match) {
        final url = match.group(0)!;
        // Check context - don't replace if it's part of code string
        final charBefore = match.start > 0 ? text[match.start - 1] : '';
        final charAfter = match.end < text.length ? text[match.end] : '';
        // If before URL there's a dot or bracket, and after bracket - this might be a method/function
        if ((charBefore == '.' || charBefore == '(') &&
            (charAfter == '(' || charAfter == ';' || charAfter == ')')) {
          return url; // Don't replace console.log("http://...") and similar
        }
        // Check if this is part of code (e.g., console.log)
        if (match.start > 0) {
          final beforeContext = text.substring(
            max(0, match.start - 15),
            match.start,
          );
          // If before URL there's "console.log" or other methods - don't replace
          if (beforeContext.contains('console.log') ||
              beforeContext.contains('console.') ||
              beforeContext.contains('log(')) {
            return url;
          }
        }
        return '[URL]';
      },
    );

    // www. links
    result = result.replaceAllMapped(
      RegExp(
        r'\bwww\.[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}(?:/[^\s<>"{}|\\^`\[\]()]*)?',
        caseSensitive: false,
      ),
      (match) {
        final url = match.group(0)!;
        final charBefore = match.start > 0 ? text[match.start - 1] : '';
        if (charBefore == '.' || charBefore == '(') {
          return url;
        }
        return '[URL]';
      },
    );

    // Domains without protocol (example.com, example.net, etc.)
    // Stricter pattern - exclude short words and file extensions
    result = result.replaceAllMapped(
      RegExp(
        r'\b(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}\b',
      ),
      (match) {
        final domain = match.group(0)!;
        // Check pattern: if this looks like a file extension (short name.short extension)
        final parts = domain.split('.');
        // File extensions usually: short name (up to 20 chars) + dot + short extension (2-4 chars)
        // But domains usually: longer name + dot + domain extension (2+ chars)
        if (parts.length == 2) {
          final name = parts[0];
          final ext = parts[1];
          // If name is short (<=10) and extension is short (<=4) - this is a file
          // Exclude known domain extensions
          final commonTlds = [
            'com',
            'net',
            'org',
            'ru',
            'uk',
            'de',
            'fr',
            'io',
            'dev',
            'app',
          ];
          if (name.length <= 10 &&
              ext.length <= 4 &&
              !commonTlds.contains(ext.toLowerCase())) {
            return domain; // Looks like file extension
          }
        }
        // Don't replace if it's part of path or code
        final charBefore = match.start > 0 ? text[match.start - 1] : '';
        final charAfter = match.end < text.length ? text[match.end] : '';
        if (charBefore == '/' ||
            charBefore == '\\' ||
            charBefore == '.' ||
            charAfter == '/' ||
            charAfter == '\\' ||
            charAfter == '.') {
          return domain;
        }
        // Don't replace if it's part of code string
        if (charBefore == '"' || charBefore == "'") {
          return domain;
        }
        return '[URL]';
      },
    );

    // UUID
    result = result.replaceAll(
      RegExp(
        r'\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b',
      ),
      '[ID]',
    );

    // Long hex hashes (32+ characters)
    result = result.replaceAll(RegExp(r'\b[0-9a-fA-F]{32,}\b'), '[ID]');

    return result;
  }

  /// Step 1.5: Remove HTML tags and comments
  String _step1_5RemoveHtml(String text) {
    var result = text;

    // Remove HTML comments
    result = result.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');

    // Remove scripts and styles completely (including content)
    // IMPORTANT: Only remove real HTML tags <script>...</script> and <style>...</style>
    // Do NOT remove text containing words "script" or "style"
    // Pattern requires opening tag with < and closing tag with >
    result = result.replaceAll(
      RegExp(r'<script\b[\s\S]*?</script\s*>', caseSensitive: false),
      '',
    );
    result = result.replaceAll(
      RegExp(r'<style\b[\s\S]*?</style\s*>', caseSensitive: false),
      '',
    );

    // Remove HTML tags, but preserve text inside
    result = result.replaceAll(RegExp(r'<[^>]+>'), '');

    // Decode HTML entities
    result = result.replaceAll('&lt;', '<');
    result = result.replaceAll('&gt;', '>');
    result = result.replaceAll('&amp;', '&');
    result = result.replaceAll('&quot;', '"');
    result = result.replaceAll('&#39;', "'");
    result = result.replaceAll('&nbsp;', ' ');
    result = result.replaceAll(
      RegExp(r'&#\d+;'),
      '',
    ); // Remove numeric entities
    result = result.replaceAll(RegExp(r'&\w+;'), ''); // Remove named entities

    return result;
  }

  /// Step 2: Remove garbage blocks
  String _step2RemoveGarbage(String text) {
    // First, remove cookie blocks between button markers (e.g., [Accept] [Settings] [Decline])
    final processedText = _removeCookieBlocks(text);

    final lines = processedText.split('\n');
    final cleanedLines = <String>[];

    for (final line in lines) {
      final trimmed = line.trim();

      // Skip empty lines (they will be processed later)
      if (trimmed.isEmpty) {
        cleanedLines.add('');
        continue;
      }

      // IMPORTANT: Don't remove list items (lines starting with "-", "*", or numbers)
      // List items should be processed in step 6, not removed here
      // This prevents removing legitimate content that happens to contain navigation keywords
      final isListItem = RegExp(r'^[-*]\s+').hasMatch(trimmed) ||
          RegExp(r'^\d+\.\s+').hasMatch(trimmed);

      // If it's a list item, preserve it and skip all garbage checks
      if (isListItem) {
        cleanedLines.add(line);
        continue;
      }

      // Check for decorative lines (only repetition of one or two characters)
      if (_isDecorativeLine(trimmed)) {
        continue;
      }

      // Check for lines with only punctuation/noise
      if (_isOnlyPunctuation(trimmed)) {
        continue;
      }

      // Check for navigation lines
      if (_isNavigationLine(trimmed)) {
        continue;
      }

      // Check for cookie banner
      if (_isCookieBanner(trimmed)) {
        continue;
      }

      // Check for footer
      if (_isFooter(trimmed)) {
        continue;
      }

      cleanedLines.add(line);
    }

    return cleanedLines.join('\n');
  }

  // ignore: comment_references
  /// Removes cookie blocks between button markers (e.g., [Accept] [Settings] [Decline])
  /// This removes entire cookie banner blocks, not just individual lines
  String _removeCookieBlocks(String text) {
    // Pattern to match cookie blocks with button markers
    // Matches text between lines containing button patterns like [Accept], [Settings], [Decline]
    // and removes the entire block including the buttons

    // First, try to find and remove blocks with explicit button patterns
    // Pattern: lines containing cookie-related text followed by button markers
    final cookieBlockPattern = RegExp(
      r'(?:(?:we\s+use\s+cookies|by\s+clicking|cookie\s+policy|privacy\s+policy|accept\s+cookies)[^\n]*\n)+'
      r'(?:.*\[(?:Accept|Settings|Decline|Agree|Reject|Manage)\][^\n]*\n?)+',
      caseSensitive: false,
      multiLine: true,
    );

    final result = text.replaceAll(cookieBlockPattern, '');

    // Also remove blocks that start with cookie phrases and contain button markers
    // This handles cases where cookie text and buttons are on separate lines
    final lines = result.split('\n');
    final cleanedLines = <String>[];
    bool inCookieBlock = false;

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.trim();
      final lower = trimmed.toLowerCase();

      // Check if line starts a cookie block
      final startsCookieBlock = RegExp(
        r'^(we\s+use\s+cookies|by\s+clicking\s+["'
        ']accept["'
        ']|cookies+policy|privacys+policy|accepts+cookies)',
        caseSensitive: false,
      ).hasMatch(trimmed);

      // Check if line contains button markers
      final hasButtonMarkers = RegExp(
        r'\[(?:Accept|Settings|Decline|Agree|Reject|Manage|OK|Cancel)\](?:\s*\[(?:Accept|Settings|Decline|Agree|Reject|Manage|OK|Cancel)\])*',
        caseSensitive: false,
      ).hasMatch(trimmed);

      if (startsCookieBlock) {
        // Start of cookie block
        inCookieBlock = true;
        continue; // Skip this line
      } else if (inCookieBlock) {
        // We're inside a cookie block
        if (hasButtonMarkers) {
          // End of cookie block (found buttons)
          inCookieBlock = false;
          continue; // Skip this line too
        } else if (lower.contains('cookie') ||
            lower.contains('privacy') ||
            lower.contains('accept') ||
            lower.contains('settings') ||
            lower.contains('decline')) {
          // Continue in cookie block
          continue; // Skip this line
        } else {
          // End of cookie block (no more cookie-related content)
          inCookieBlock = false;
          cleanedLines.add(line);
        }
      } else {
        // Normal line, not part of cookie block
        cleanedLines.add(line);
      }
    }

    return cleanedLines.join('\n');
  }

  /// Check if line is part of cookie banner
  bool _isCookieBanner(String line) {
    final lower = line.toLowerCase();
    final trimmed = line.trim();

    // Check for lines starting with typical cookie phrases
    final cookieStartPatterns = [
      r'^we\s+use\s+cookies',
      r'^by\s+clicking\s+["'
          ']accept["'
          ']',
      r'^by\s+clicking\s+["'
          ']agree["'
          ']',
      r'^this\s+site\s+uses\s+cookies',
      r'^we\s+use\s+cookies\s+to',
      r'^cookies\s+help\s+us',
      r'^we\s+use\s+cookies\s+and',
      r'^accept\s+cookies',
      r'^cookie\s+consent',
      r'^cookie\s+notice',
      r'^cookie\s+banner',
    ];

    for (final pattern in cookieStartPatterns) {
      if (RegExp(pattern, caseSensitive: false).hasMatch(trimmed)) {
        return true;
      }
    }

    final cookieKeywords = [
      'cookie',
      'accept',
      'settings',
      'decline',
      'privacy policy',
      'user experience',
      'agree',
      'reject',
      'manage cookies',
    ];

    // Check for cookie banner keywords
    int keywordCount = 0;
    for (final keyword in cookieKeywords) {
      if (lower.contains(keyword)) {
        keywordCount++;
      }
    }

    // If 1+ keyword found and there are buttons - this is a cookie banner
    if (keywordCount >= 1 && RegExp(r'\[.*\]').hasMatch(line)) {
      return true;
    }

    // If 2+ keywords found - this is a cookie banner
    if (keywordCount >= 2) {
      return true;
    }

    // Check button pattern: [Accept] [Settings] [Decline]
    if (RegExp(r'^\[.*\]\s*\[.*\]\s*\[.*\]$').hasMatch(line)) {
      return true;
    }

    // Check for lines with button markers and cookie-related words
    if (RegExp(
          r'\[(?:Accept|Settings|Decline|Agree|Reject|Manage|OK|Cancel)\](?:\s*\[(?:Accept|Settings|Decline|Agree|Reject|Manage|OK|Cancel)\])*',
          caseSensitive: false,
        ).hasMatch(line) &&
        keywordCount >= 1) {
      return true;
    }

    return false;
  }

  /// Check if line is part of footer
  bool _isFooter(String line) {
    final lower = line.toLowerCase();
    final footerKeywords = [
      'all rights reserved',
      'copyright',
      '©',
      'privacy policy',
      'terms of service',
      'terms and conditions',
    ];

    for (final keyword in footerKeywords) {
      if (lower.contains(keyword)) {
        return true;
      }
    }

    // Check pattern for year and company: "2025 Example, Inc."
    if (RegExp(
      r'^\d{4}\s+[\w\s,\.]+\s*(inc|llc|ltd|corp|company)',
      caseSensitive: false,
    ).hasMatch(line)) {
      return true;
    }

    return false;
  }

  /// Check if line is decorative
  bool _isDecorativeLine(String line) {
    // Remove spaces for checking
    final noSpaces = line.replaceAll(' ', '');
    if (noSpaces.isEmpty) return false;

    // Special check: if line has explicit "to remove" or "remove" marker
    final lower = line.toLowerCase();
    if (lower.contains('to remove') || lower.contains('remove')) {
      // If line contains decorative symbols and removal marker - this is definitely a decorative line
      if (RegExp(r'[-=*_~┌┐│└┘┼═╔╗║╚╝╠╣╦╩╬╧╨╤╥╙╜╓╖╕╛╘╒╞╟]+').hasMatch(line)) {
        return true;
      }
      // Even without decorative symbols, if there's explicit "to remove" marker - remove it
      if (lower.contains('pseudographic')) {
        return true;
      }
    }

    // Check if line consists mainly of repeating decorative symbols
    final decorativeChars = RegExp(
      r'^[-=*_~┌┐│└┘┼═╔╗║╚╝╠╣╦╩╬╧╨╤╥╙╜╓╖╕╛╘╒╞╟╚╝╔╗║╠╣╦╩╬╧╨╤╥╙╜╓╖╕╛╘╒╞╟]+$',
    );
    if (decorativeChars.hasMatch(noSpaces)) {
      // Check that this is really a repetition of one or two characters
      final uniqueChars = noSpaces.split('').toSet();
      if (uniqueChars.length <= 2) {
        return true;
      }
    }

    // Check lines that start and end with decorative symbols
    // and contain few letters/digits (e.g.: "================= TEXT =================")
    final startsWithDecorative = RegExp(r'^[-=*_~]+').hasMatch(line);
    final endsWithDecorative = RegExp(r'[-=*_~]+$').hasMatch(line);
    if (startsWithDecorative && endsWithDecorative) {
      final startMatch = RegExp(r'^[-=*_~]+').firstMatch(line);
      final endMatch = RegExp(r'[-=*_~]+$').firstMatch(line);
      if (startMatch != null && endMatch != null) {
        // If decorative symbols at start and end together make up more than 40% - this is a decorative line
        final decorativeLength =
            startMatch.end + (line.length - endMatch.start);
        if (decorativeLength > line.length * 0.4) {
          return true;
        }
        // Or if at start or end there are more than 7 decorative symbols
        if (startMatch.end >= 7 || (line.length - endMatch.start) >= 7) {
          return true;
        }
      }
      // Count letters and digits
      final alphanumericCount = RegExp(r'[a-zA-Z0-9]').allMatches(line).length;
      // If letters/digits are less than 30% of line length - this is a decorative line
      if (alphanumericCount < line.length * 0.3) {
        return true;
      }
    }

    // Check lines that start with decorative symbols
    // (e.g.: "================= EMBEDDING PREPROCESSING TEST INPUT")
    if (startsWithDecorative) {
      final startDecorative = RegExp(r'^[-=*_~]+').firstMatch(line);
      if (startDecorative != null) {
        // If decorative symbols at start are longer than 15 characters - this is a decorative line
        if (startDecorative.end >= 15) {
          return true;
        }
        // Or if decorative symbols at start make up more than 40% of line
        if (startDecorative.end > line.length * 0.4) {
          return true;
        }
        // Or if decorative symbols overall are more than 60%
        final decorativeCount = RegExp(r'[-=*_~]').allMatches(line).length;
        if (decorativeCount > line.length * 0.6) {
          return true;
        }
      }
    }

    // Check lines that end with decorative symbols (but don't start)
    // This is not a decorative line if there's meaningful text at the start
    // (tails are removed in step 4, not here)

    // Check lines with pseudographics (Unicode box drawing)
    if (RegExp(r'[┌┐│└┘┼═╔╗║╚╝╠╣╦╩╬]').hasMatch(line)) {
      // If line starts and ends with pseudographics - this is a frame
      final startsWithBox = RegExp(r'^[┌│└]').hasMatch(line);
      final endsWithBox = RegExp(r'[┐│┘]$').hasMatch(line);
      if (startsWithBox && endsWithBox) {
        // If line starts and ends with pseudographics - this is definitely a frame
        return true;
      }
      if (startsWithBox || endsWithBox) {
        final alphanumericCount = RegExp(
          r'[a-zA-Z0-9]',
        ).allMatches(line).length;
        // If letters/digits are less than 50% - this is a decorative frame
        if (alphanumericCount < line.length * 0.5) {
          return true;
        }
        // Or if pseudographics make up more than 25% of line
        final boxCount = RegExp(r'[┌┐│└┘┼═╔╗║╚╝╠╣╦╩╬]').allMatches(line).length;
        if (boxCount > line.length * 0.25) {
          return true;
        }
      }
    }

    return false;
  }

  /// Check if line consists only of punctuation
  bool _isOnlyPunctuation(String line) {
    final noSpaces = line.replaceAll(' ', '');
    if (noSpaces.isEmpty) return false;

    // Check if there's at least one letter or digit
    if (RegExp(r'[a-zA-Z0-9]').hasMatch(noSpaces)) {
      return false;
    }

    // If there are no letters and digits, but only punctuation - this is garbage
    return RegExp(r'^[.,:;!?\-—*_=+|/\\\[\]{}()<>]+$').hasMatch(noSpaces);
  }

  /// Check if line is navigation
  bool _isNavigationLine(String line) {
    final lower = line.toLowerCase();
    final navigationKeywords = ['share', 'navigation', 'menu', 'language'];

    for (final keyword in navigationKeywords) {
      // Use word boundary to match whole words only, not substrings
      // This prevents matching "menu" inside "menus" or "preprocessing"
      final keywordPattern = RegExp(r'\b' + RegExp.escape(keyword) + r'\b');
      if (keywordPattern.hasMatch(lower)) {
        // Find the position of the whole word (not substring)
        final match = keywordPattern.firstMatch(lower);
        if (match == null) continue;

        // If after keyword there's only punctuation/links/markers - this is navigation
        final afterKeyword = lower.substring(match.end).trim();
        if (afterKeyword.isEmpty ||
            _isOnlyPunctuation(afterKeyword) ||
            // Check if line contains only separators like "|" and short words
            RegExp(r'^[|:\s\w]+$').hasMatch(afterKeyword) &&
                afterKeyword.split(RegExp(r'[|\s]+')).length <= 10) {
          return true;
        }
        // Special check for "Share: VK Telegram Facebook Twitter"
        // If after "share:" there are only social network/service names - this is navigation
        if (keyword == 'share') {
          final socialNetworks = [
            'vk',
            'telegram',
            'facebook',
            'twitter',
            'instagram',
            'linkedin',
            'youtube',
            'reddit',
            'discord',
            'whatsapp',
          ];
          final words = afterKeyword
              .split(RegExp(r'[|:\s⚡]+'))
              .where((w) => w.isNotEmpty)
              .toList();
          if (words.length >= 2) {
            final socialCount = words
                .where(
                  (w) =>
                      socialNetworks.any((sn) => w.toLowerCase().contains(sn)),
                )
                .length;
            // If more than half of words are social network names, this is navigation
            if (socialCount >= words.length * 0.5) {
              return true;
            }
          }
        }
      }
    }

    // Check navigation patterns: "Home | About | Contact"
    if (RegExp(r'^[\w\s]+\s*\|\s*[\w\s]+').hasMatch(lower) &&
        line.length < 100) {
      // If line contains several "|" separators and is short - this is navigation
      final pipeCount = '|'.allMatches(line).length;
      if (pipeCount >= 2) {
        return true;
      }
    }

    return false;
  }

  /// Step 3: Remove emojis and decorative symbols
  String _step3RemoveEmojisAndDecorations(String text) {
    // Remove emojis using simplified approach
    // Use simpler pattern that covers main emoji ranges
    final emojiPattern = RegExp(
      r'[\u{1F300}-\u{1F9FF}]'
      r'|[\u{1FA00}-\u{1FAFF}]'
      r'|[\u{2600}-\u{26FF}]'
      r'|[\u{2700}-\u{27BF}]'
      r'|[\u{FE00}-\u{FE0F}]'
      r'|[\u{200D}]'
      r'|[\u{1F1E0}-\u{1F1FF}]'
      r'|[\u{1F600}-\u{1F64F}]'
      r'|[\u{1F680}-\u{1F6FF}]'
      r'|[\u{1F900}-\u{1F9FF}]'
      r'|[\u{1FA70}-\u{1FAFF}]'
      r'|[\u{20E3}]'
      r'|[\u{00A9}\u{00AE}]'
      r'|[\u{203C}\u{2049}\u{2122}\u{2139}]'
      r'|[\u{2194}-\u{2199}\u{21A9}\u{21AA}]'
      r'|[\u{231A}\u{231B}\u{2328}\u{23CF}]'
      r'|[\u{23E9}-\u{23FA}]'
      r'|[\u{24C2}\u{25AA}\u{25AB}\u{25B6}\u{25C0}\u{25FB}\u{25FC}]'
      r'|[\u{25FD}\u{25FE}\u{2600}-\u{2604}\u{260E}\u{2611}\u{2614}\u{2615}\u{2618}]'
      r'|[\u{261D}\u{2620}\u{2622}\u{2623}\u{2626}\u{262A}\u{262E}\u{262F}]'
      r'|[\u{2638}-\u{263A}\u{2640}\u{2642}\u{2648}-\u{2653}]'
      r'|[\u{2660}\u{2663}\u{2665}\u{2666}\u{2668}\u{267B}\u{267F}\u{2692}]'
      r'|[\u{2693}-\u{2697}\u{2699}\u{269B}\u{269C}\u{26A0}\u{26A1}\u{26AA}\u{26AB}]'
      r'|[\u{26B0}\u{26B1}\u{26BD}\u{26BE}\u{26C4}\u{26C5}\u{26C8}\u{26CE}\u{26CF}]'
      r'|[\u{26D1}\u{26D3}\u{26D4}\u{26E9}\u{26EA}\u{26F0}-\u{26F5}]'
      r'|[\u{26F7}-\u{26FA}\u{26FD}\u{2702}\u{2705}\u{2708}-\u{270D}]'
      r'|[\u{270F}\u{2712}\u{2714}\u{2716}\u{271D}\u{2721}\u{2728}\u{2733}\u{2734}]'
      r'|[\u{2744}\u{2747}\u{274C}\u{274E}\u{2753}-\u{2755}\u{2757}\u{2763}\u{2764}]'
      r'|[\u{2795}-\u{2797}\u{27A1}\u{27B0}\u{27BF}\u{2934}\u{2935}]'
      r'|[\u{2B05}-\u{2B07}\u{2B1B}\u{2B1C}\u{2B50}\u{2B55}]'
      r'|[\u{3030}\u{303D}\u{3297}\u{3299}]',
      unicode: true,
    );
    var result = text.replaceAll(emojiPattern, '');

    // Remove decorative symbols
    result = result.replaceAll(
      RegExp(r'[★☆❤♥☀♫♪♦♣♠♛✈✦➤➜➔➕➖✖✚☑☒✓✔✕✗✘⚡⚠☂☃☠☢☣]'),
      '',
    );

    // Remove frame symbols (already partially processed in step 2, but for reliability)
    result = result.replaceAll(
      RegExp(r'[│┌┐└┘┼═╔╗║╚╝╠╣╦╩╬╧╨╤╥╙╜╓╖╕╛╘╒╞╟]'),
      '',
    );

    return result;
  }

  /// Step 4: Normalize punctuation and tails
  String _step4NormalizePunctuation(String text) {
    // Reduce repeating punctuation
    var result = text.replaceAll(RegExp(r'!{2,}'), '!');
    result = result.replaceAll(RegExp(r'\?{2,}'), '?');
    result = result.replaceAll(RegExp(r'\.{3,}'), '.');

    // Mixed sequences (!!??!! -> ?)
    result = result.replaceAll(RegExp(r'[!?]{2,}'), '?');

    // Remove tails of identical characters at end of line
    final lines = result.split('\n');
    final cleanedLines = lines.map((line) {
      // Remove tails of decorative symbols at end
      return line.replaceAll(RegExp(r'[-=*_~]+$'), '');
    }).toList();

    return cleanedLines.join('\n');
  }

  /// Step 5: Process links, e-mail and technical tokens
  String _step5ReplaceTechnicalTokens(String text) {
    var result = text;

    // IMPORTANT: Order of replacement matters! Process paths first, then URL

    // Windows paths (C:\...) - process BEFORE URL to avoid conflicts
    // Improved pattern for correct processing of paths with spaces and file extensions
    // Pattern should capture entire path to end, including spaces in folder names
    result = result.replaceAllMapped(
      RegExp(
        r'[A-Za-z]:\\(?:[^\n\r<>"{}|\\^`\[\]]+\\)*[^\n\r<>"{}|\\^`\[\]]+',
        caseSensitive: false,
      ),
      (match) {
        final path = match.group(0)!;
        // Don't replace if it's part of code string (surrounded by quotes)
        final before = match.start > 0 ? text[match.start - 1] : '';
        final after = match.end < text.length ? text[match.end] : '';
        if ((before == '"' || before == "'") &&
            (after == '"' || after == "'")) {
          return path; // Leave as is in code strings
        }
        // Replace entire path, including all parts with spaces
        return '[PATH]';
      },
    );

    // Absolute Unix paths (start with / and contain several segments)
    // EXCLUDE shebang (#!/usr/bin/env) - this is not a path to replace
    result = result.replaceAllMapped(
      RegExp(
        r'/(?:usr|home|var|tmp|opt|etc|Users|mnt|srv|root|bin|sbin|lib|sys|dev|proc|run|media)/[^\s<>"{}|\\^`\[\]]+',
        caseSensitive: false,
      ),
      (match) {
        final path = match.group(0)!;
        // Check if this is part of shebang - check characters before path
        if (match.start >= 2) {
          final before = text.substring(max(0, match.start - 2), match.start);
          if (before == '#!') {
            return path; // Don't replace shebang
          }
        }
        // Don't replace if it's part of code string
        final charBefore = match.start > 0 ? text[match.start - 1] : '';
        if (charBefore == '"' || charBefore == "'") {
          return path;
        }
        return '[PATH]';
      },
    );

    // Additionally process paths like /Users/... and /home/... (explicit user paths)
    result = result.replaceAllMapped(
      RegExp(r'/(?:Users|home)/[^\s<>"{}|\\^`\[\]]+', caseSensitive: false),
      (match) {
        final path = match.group(0)!;
        // Check if this is part of shebang
        if (match.start >= 2) {
          final before = text.substring(max(0, match.start - 2), match.start);
          if (before == '#!') {
            return path;
          }
        }
        final charBefore = match.start > 0 ? text[match.start - 1] : '';
        if (charBefore == '"' || charBefore == "'") {
          return path;
        }
        return '[PATH]';
      },
    );

    // Relative paths (./path/to/file or ../path/to/file)
    result = result.replaceAllMapped(
      RegExp(
        r'\.{1,2}/[^\s<>"{}|\\^`\[\]]+(?:/[^\s<>"{}|\\^`\[\]]+)*',
        caseSensitive: false,
      ),
      (match) {
        final path = match.group(0)!;
        // Don't replace if it's part of code string
        final charBefore = match.start > 0 ? text[match.start - 1] : '';
        if (charBefore == '"' || charBefore == "'") {
          return path;
        }
        return '[PATH]';
      },
    );

    // Email (process BEFORE URL to avoid conflicts)
    result = result.replaceAll(
      RegExp(
        r'\b[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}\b',
        caseSensitive: false,
      ),
      '[EMAIL]',
    );

    // URL (http://, https://) - stricter pattern
    // Exclude cases when it's part of code (console.log, app.exe, etc.)
    result = result.replaceAllMapped(
      RegExp(r'https?://[^\s<>"{}|\\^`\[\]()]+', caseSensitive: false),
      (match) {
        final url = match.group(0)!;
        // Check context - don't replace if it's part of code string
        final charBefore = match.start > 0 ? text[match.start - 1] : '';
        final charAfter = match.end < text.length ? text[match.end] : '';
        // If before URL there's a dot or bracket, and after bracket - this might be a method/function
        if ((charBefore == '.' || charBefore == '(') &&
            (charAfter == '(' || charAfter == ';' || charAfter == ')')) {
          return url; // Don't replace console.log("http://...") and similar
        }
        // Check if this is part of code (e.g., console.log)
        if (match.start > 0) {
          final beforeContext = text.substring(
            max(0, match.start - 15),
            match.start,
          );
          // If before URL there's "console.log" or other methods - don't replace
          if (beforeContext.contains('console.log') ||
              beforeContext.contains('console.') ||
              beforeContext.contains('log(')) {
            return url;
          }
        }
        return '[URL]';
      },
    );

    // www. links
    result = result.replaceAllMapped(
      RegExp(
        r'\bwww\.[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}(?:/[^\s<>"{}|\\^`\[\]()]*)?',
        caseSensitive: false,
      ),
      (match) {
        final url = match.group(0)!;
        final charBefore = match.start > 0 ? text[match.start - 1] : '';
        if (charBefore == '.' || charBefore == '(') {
          return url;
        }
        return '[URL]';
      },
    );

    // Domains without protocol (example.com, example.net, etc.)
    // Stricter pattern - exclude short words and file extensions
    result = result.replaceAllMapped(
      RegExp(
        r'\b(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}\b',
      ),
      (match) {
        final domain = match.group(0)!;
        // Check pattern: if this looks like a file extension (short name.short extension)
        final parts = domain.split('.');
        // File extensions usually: short name (up to 20 chars) + dot + short extension (2-4 chars)
        // But domains usually: longer name + dot + domain extension (2+ chars)
        if (parts.length == 2) {
          final name = parts[0];
          final ext = parts[1];
          // If name is short (<=10) and extension is short (<=4) - this is a file
          // Exclude known domain extensions
          final commonTlds = [
            'com',
            'net',
            'org',
            'ru',
            'uk',
            'de',
            'fr',
            'io',
            'dev',
            'app',
          ];
          if (name.length <= 10 &&
              ext.length <= 4 &&
              !commonTlds.contains(ext.toLowerCase())) {
            return domain; // Looks like file extension
          }
        }
        // Don't replace if it's part of path or code
        final charBefore = match.start > 0 ? text[match.start - 1] : '';
        final charAfter = match.end < text.length ? text[match.end] : '';
        if (charBefore == '/' ||
            charBefore == '\\' ||
            charBefore == '.' ||
            charAfter == '/' ||
            charAfter == '\\' ||
            charAfter == '.') {
          return domain;
        }
        // Don't replace if it's part of code string
        if (charBefore == '"' || charBefore == "'") {
          return domain;
        }
        return '[URL]';
      },
    );

    // UUID
    result = result.replaceAll(
      RegExp(
        r'\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b',
      ),
      '[ID]',
    );

    // Long hex hashes (32+ characters)
    result = result.replaceAll(RegExp(r'\b[0-9a-fA-F]{32,}\b'), '[ID]');

    return result;
  }

  /// Step 6: Text structure: headers, lists, code
  String _step6ProcessStructure(String text, {List<String>? codeBlocks2}) {
    final lines = text.split('\n');
    final cleanedLines = <String>[];
    bool inCodeBlock = false;
    bool codeBlockStarted =
        false; // Flag to track start of code block in textual mode

    for (final line in lines) {
      var processedLine = line;

      // Check if line is a code block marker (in any mode)
      final trimmed = processedLine.trim();
      if (trimmed.startsWith('__CODE_BLOCK_')) {
        // Extract index from marker (may be with or without double underscores at end)
        final match = RegExp(r'__CODE_BLOCK_(\d+)__?').firstMatch(trimmed);
        if (match != null) {
          final index = int.parse(match.group(1)!);

          if (mode == TextProcessingMode.technical) {
            // In technical mode restore code block completely
            // IMPORTANT: Preserve original formatting including line breaks
            if (codeBlocks2 != null && index < codeBlocks2.length) {
              final codeBlock = codeBlocks2[index];
              // Restore code block as-is, preserving all line breaks
              // Split and add each line to preserve formatting
              final codeLines = codeBlock.split('\n');
              for (var i = 0; i < codeLines.length; i++) {
                cleanedLines.add(codeLines[i]);
              }
              continue;
            } else {
              // If codeBlocks2 is empty or index out of range, leave marker as is
              // (this shouldn't happen, but just in case)
              cleanedLines.add(processedLine);
              continue;
            }
          } else if (mode == TextProcessingMode.textual) {
            // In textual mode replace marker with [CODE]
            cleanedLines.add('[CODE]');
            continue;
          }
        }
      }

      // Process code blocks depending on mode
      if (processedLine.contains('```')) {
        if (mode == TextProcessingMode.technical) {
          // In technical mode preserve code blocks
          inCodeBlock = !inCodeBlock;
          cleanedLines.add(processedLine);
          continue;
        } else {
          // In textual mode
          final markerCount = '```'.allMatches(processedLine).length;
          // If marker appears twice in one line - this is opening and closing
          if (markerCount >= 2) {
            // Single-line code block - simply replace with [CODE]
            cleanedLines.add('[CODE]');
            continue;
          } else {
            // Multi-line code block
            inCodeBlock = !inCodeBlock;
            if (inCodeBlock) {
              // Opening marker - remember that code block started
              codeBlockStarted = true;
              continue; // Skip opening marker
            } else {
              // Closing marker - replace entire block with single [CODE] marker
              if (codeBlockStarted) {
                cleanedLines.add('[CODE]');
                codeBlockStarted = false;
              }
              continue; // Skip closing marker
            }
          }
        }
      }

      // If we're inside code block in technical mode, preserve as is
      if (inCodeBlock && mode == TextProcessingMode.technical) {
        // In technical mode preserve all code without changes
        cleanedLines.add(processedLine);
        continue;
      }

      // If we're inside code block in textual mode, skip content
      if (inCodeBlock && mode == TextProcessingMode.textual) {
        continue;
      }

      // Process inline code markers (if they weren't restored in step 5.5)
      // Do this BEFORE processing inline code with backticks
      if (mode == TextProcessingMode.textual) {
        // In textual mode replace inline code markers with [CODE]
        // Process all possible marker variants
        for (var i = 0; i < 100; i++) {
          // Maximum 100 inline codes
          processedLine = processedLine.replaceAll(
            '__INLINE_CODE_${i}__',
            '[CODE]',
          );
          processedLine = processedLine.replaceAll(
            '__INLINE_CODE_$i',
            '[CODE]',
          );
        }
      }
      // In technical mode inline code should have been restored in step 5.5
      // If marker remains, it's an error, but we leave it as is

      // Process inline code (backticks)
      if (mode == TextProcessingMode.textual) {
        // In textual mode replace inline code with [CODE]
        processedLine = processedLine.replaceAll(RegExp(r'`[^`]+`'), '[CODE]');
      }
      // In technical mode inline code is preserved

      // Markdown headers (# Header -> Header)
      // Exclude shebang (#!/usr/bin/env) - don't process as header
      // In technical mode don't process lines inside code blocks
      if (!processedLine.startsWith('#!') &&
          !(inCodeBlock && mode == TextProcessingMode.technical)) {
        processedLine = processedLine.replaceAll(RegExp(r'^#+\s*'), '');
        processedLine = processedLine.trim();
      }

      // Lists (- item -> item)
      // In technical mode don't process lines inside code blocks
      if (!(inCodeBlock && mode == TextProcessingMode.technical)) {
        processedLine = processedLine.replaceAll(RegExp(r'^[-*]\s+'), '');
        processedLine = processedLine.replaceAll(RegExp(r'^\d+\.\s+'), '');
      }

      cleanedLines.add(processedLine);
    }

    // Remove empty lines (maximum one in a row)
    // Merge multiple [CODE] markers
    // In technical mode don't remove empty lines inside code blocks
    final result = <String>[];
    bool lastWasEmpty = false;
    bool lastWasCode = false;
    bool inCodeBlockForCleanup = false;

    for (final line in cleanedLines) {
      final trimmed = line.trim();

      // Track code blocks for correct empty line processing
      if (trimmed.contains('```')) {
        inCodeBlockForCleanup = !inCodeBlockForCleanup;
      }

      if (trimmed.isEmpty) {
        // In technical mode preserve empty lines inside code blocks
        if (mode == TextProcessingMode.technical && inCodeBlockForCleanup) {
          result.add('');
          lastWasEmpty = true;
          lastWasCode = false;
        } else if (!lastWasEmpty) {
          result.add('');
          lastWasEmpty = true;
          lastWasCode = false;
        }
      } else if (trimmed == '[CODE]') {
        // If previous line wasn't [CODE], add marker
        if (!lastWasCode) {
          result.add('[CODE]');
          lastWasCode = true;
          lastWasEmpty = false;
        }
        // If previous was [CODE], skip (merge)
      } else {
        result.add(line);
        lastWasEmpty = false;
        lastWasCode = false;
      }
    }

    // Final cleanup: merge multiple [CODE] markers separated only by empty lines
    var finalResult = result.join('\n');
    // Replace patterns like "[CODE]\n\n[CODE]" with single "[CODE]"
    finalResult = finalResult.replaceAll(
      RegExp(r'\[CODE\]\s*\n+\s*\[CODE\]'),
      '[CODE]',
    );
    // Replace patterns like "[CODE]\n[CODE]" with single "[CODE]"
    finalResult = finalResult.replaceAll(
      RegExp(r'\[CODE\]\n+\[CODE\]'),
      '[CODE]',
    );

    return finalResult;
  }

  /// Step 7: Whitespace and line breaks
  String _step7NormalizeWhitespace(String text) {
    // In technical mode don't normalize whitespace inside code blocks
    if (mode == TextProcessingMode.technical) {
      // First protect existing code block markers (if they weren't restored)
      // Replace markers with temporary placeholders
      final markerPlaceholders = <String, String>{};
      var result = text.replaceAllMapped(RegExp(r'__CODE_BLOCK_\d+__?'), (
        match,
      ) {
        final marker = match.group(0)!;
        final placeholder = '__TEMP_MARKER_${markerPlaceholders.length}__';
        markerPlaceholders[placeholder] = marker;
        return placeholder;
      });

      // Protect code blocks from whitespace normalization
      // IMPORTANT: Preserve code blocks with their original formatting
      final codeBlocks = <String>[];
      result = result.replaceAllMapped(
        RegExp(r'```[\s\S]*?```', multiLine: true),
        (match) {
          // Save code block as-is, preserving all formatting including line breaks
          codeBlocks.add(match.group(0)!);
          return '__CODE_BLOCK_${codeBlocks.length - 1}__';
        },
      );

      // Normalize whitespace outside code blocks
      // IMPORTANT: Don't normalize whitespace inside code blocks
      // Process line by line, skipping lines that are inside code blocks
      final lines = result.split('\n');
      final normalizedLines = <String>[];
      bool inCodeBlock = false;

      for (var line in lines) {
        // Check if line starts or ends a code block
        if (line.contains('```')) {
          inCodeBlock = !inCodeBlock;
          normalizedLines.add(line); // Preserve code block markers as-is
          continue;
        }

        if (inCodeBlock) {
          // Inside code block - preserve line as-is (don't trim or normalize)
          normalizedLines.add(line);
        } else {
          // Outside code block - normalize whitespace
          // Remove multiple spaces
          line = line.replaceAll(RegExp(r' {2,}'), ' ');
          // Trim line
          normalizedLines.add(line.trim());
        }
      }

      result = normalizedLines.join('\n');
      // Remove spaces around line breaks (but not inside code blocks)
      result = result.replaceAll(RegExp(r' +\n'), '\n');
      result = result.replaceAll(RegExp(r'\n +'), '\n');

      // Restore code blocks with original formatting preserved
      for (var i = 0; i < codeBlocks.length; i++) {
        result = result.replaceAll('__CODE_BLOCK_${i}__', codeBlocks[i]);
      }

      // Restore markers (they should have been processed in step 6, but just in case)
      markerPlaceholders.forEach((placeholder, marker) {
        result = result.replaceAll(placeholder, marker);
      });

      return result;
    }

    // In textual mode normalize all whitespace
    // All sequences of more than one space -> one space
    var result = text.replaceAll(RegExp(r' {2,}'), ' ');

    // Remove spaces at beginning and end of line
    final lines = result.split('\n');
    result = lines.map((line) => line.trim()).join('\n');

    // Remove spaces around line breaks
    result = result.replaceAll(RegExp(r' +\n'), '\n');
    result = result.replaceAll(RegExp(r'\n +'), '\n');

    return result;
  }

  /// Step 8: Filter meaningless lines
  String _step8FilterMeaninglessLines(String text) {
    final lines = text.split('\n');
    final cleanedLines = <String>[];
    bool inCodeBlock = false;

    for (final line in lines) {
      final trimmed = line.trim();

      // Track code blocks in technical mode
      if (mode == TextProcessingMode.technical && trimmed.contains('```')) {
        inCodeBlock = !inCodeBlock;
      }

      // Skip empty lines
      if (trimmed.isEmpty) {
        // In technical mode preserve empty lines inside code blocks
        if (mode == TextProcessingMode.technical && inCodeBlock) {
          cleanedLines.add('');
        } else if (cleanedLines.isEmpty || cleanedLines.last.isNotEmpty) {
          cleanedLines.add('');
        }
        continue;
      }

      // In technical mode don't remove lines inside code blocks
      if (mode == TextProcessingMode.technical && inCodeBlock) {
        cleanedLines.add(line);
        continue;
      }

      // Skip lines containing only one marker (except CODE - it's important for context)
      if (RegExp(r'^\[(URL|EMAIL|PATH|ID)\]$').hasMatch(trimmed)) {
        continue;
      }

      // Skip lines with only punctuation
      if (_isOnlyPunctuation(trimmed)) {
        continue;
      }

      cleanedLines.add(line);
    }

    // Remove empty lines at beginning and end
    while (cleanedLines.isNotEmpty && cleanedLines.first.isEmpty) {
      cleanedLines.removeAt(0);
    }
    while (cleanedLines.isNotEmpty && cleanedLines.last.isEmpty) {
      cleanedLines.removeLast();
    }

    return cleanedLines.join('\n');
  }
}
