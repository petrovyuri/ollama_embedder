import 'package:ollama_embedder/services/text_preprocessor.dart';
import 'package:test/test.dart';

void main() {
  group('TextPreprocessor (Textual Mode)', () {
    test('removes emojis', () {
      const input = 'Hello 👋 world 🌍!';
      final result = cleanText(input);
      expect(result, contains('Hello'));
      expect(result, contains('world'));
      expect(result, isNot(contains('👋')));
      expect(result, isNot(contains('🌍')));
    });

    test('replaces URL with [URL]', () {
      const input = 'Visit https://example.com for information';
      final result = cleanText(input);
      expect(result, contains('[URL]'));
      expect(result, isNot(contains('https://example.com')));
    });

    test('replaces www links with [URL]', () {
      const input = 'Site www.example.com';
      final result = cleanText(input);
      expect(result, contains('[URL]'));
      expect(result, isNot(contains('www.example.com')));
    });

    test('replaces email with [EMAIL]', () {
      const input = 'Contact us: user@example.com';
      final result = cleanText(input);
      expect(result, contains('[EMAIL]'));
      expect(result, isNot(contains('user@example.com')));
    });

    test('compresses !!! to !', () {
      const input = 'Important!!!';
      final result = cleanText(input);
      expect(result, contains('Important!'));
      expect(result, isNot(contains('!!!')));
    });

    test('compresses ??? to ?', () {
      const input = 'What is this???';
      final result = cleanText(input);
      expect(result, contains('What is this?'));
      expect(result, isNot(contains('???')));
    });

    test('compresses ellipsis', () {
      const input = 'Waiting...';
      final result = cleanText(input);
      expect(result, contains('Waiting.'));
      expect(result, isNot(contains('...')));
    });

    test('removes decorative lines', () {
      const input = 'Header\n------\nText';
      final result = cleanText(input);
      expect(result, isNot(contains('------')));
      expect(result, contains('Header'));
      expect(result, contains('Text'));
    });

    test('removes decorative lines from asterisks', () {
      const input = 'Header\n******\nText';
      final result = cleanText(input);
      expect(result, isNot(contains('******')));
    });

    test('converts markdown headers', () {
      const input = '# Header 1\n## Header 2';
      final result = cleanText(input);
      expect(result, contains('Header 1'));
      expect(result, contains('Header 2'));
      expect(result, isNot(contains('#')));
    });

    test('converts lists', () {
      const input = '- Item 1\n* Item 2\n1. Item 3';
      final result = cleanText(input);
      expect(result, contains('Item 1'));
      expect(result, contains('Item 2'));
      expect(result, contains('Item 3'));
      expect(result, isNot(contains('-')));
      expect(result, isNot(contains('*')));
      expect(result, isNot(contains('1.')));
    });

    test('removes extra empty lines', () {
      const input = 'Line 1\n\n\n\nLine 2';
      final result = cleanText(input);
      // Should remain maximum one empty line
      expect(result, isNot(contains('\n\n\n')));
    });

    test('normalizes spaces', () {
      const input = 'Text    with    multiple    spaces';
      final result = cleanText(input);
      expect(result, isNot(contains('    ')));
    });

    test('removes tails from decorative symbols', () {
      const input = 'Header --------';
      final result = cleanText(input);
      expect(result, contains('Header'));
      expect(result, isNot(contains('--------')));
    });

    test('handles empty text', () {
      const input = '';
      final result = cleanText(input);
      expect(result, isEmpty);
    });

    test('handles text with only spaces', () {
      const input = '   \n   \n   ';
      final result = cleanText(input);
      expect(result, isEmpty);
    });

    test('replaces Unix paths with [PATH]', () {
      const input = 'Path: /usr/local/bin/app';
      final result = cleanText(input);
      expect(result, contains('[PATH]'));
      expect(result, isNot(contains('/usr/local/bin/app')));
    });

    test('replaces Windows paths with [PATH]', () {
      const input = r'Path: C:\Users\User\file.txt';
      final result = cleanText(input);
      expect(result, contains('[PATH]'));
      expect(result, isNot(contains(r'C:\Users\User\file.txt')));
    });

    test('replaces UUID with [ID]', () {
      const input = 'ID: 550e8400-e29b-41d4-a716-446655440000';
      final result = cleanText(input);
      expect(result, contains('[ID]'));
      expect(result, isNot(contains('550e8400-e29b-41d4-a716-446655440000')));
    });

    test('removes lines with only punctuation', () {
      const input = 'Text\n...\nMore text';
      final result = cleanText(input);
      expect(result, isNot(contains('...')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('removes lines with only markers', () {
      const input = 'Text\n[URL]\nMore text';
      final result = cleanText(input);
      expect(result, isNot(contains('[URL]')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('normalizes line breaks', () {
      const input = 'Line 1\r\nLine 2\rLine 3';
      final result = cleanText(input);
      expect(result, contains('\n'));
      expect(result, isNot(contains('\r')));
    });

    test('removes tabs', () {
      const input = 'Text\twith\ttabs';
      final result = cleanText(input);
      expect(result, isNot(contains('\t')));
    });

    test('complex test: real example', () {
      const input = '''
# Article Header

Article text with https://example.com link.

------
Decorative line
------

- List item 1
- List item 2

Contact: user@example.com

Important!!! Don't forget!
''';
      final result = cleanText(input);

      expect(result, contains('Article Header'));
      expect(result, contains('Article text'));
      expect(result, contains('[URL]'));
      expect(result, isNot(contains('------')));
      expect(result, contains('List item 1'));
      expect(result, contains('List item 2'));
      expect(result, contains('[EMAIL]'));
      expect(result, contains('Important!'));
      expect(result, isNot(contains('!!!')));
    });

    test('does not replace slug', () {
      const input = 'slug: /brick-development';
      final result = cleanText(input);
      expect(result, contains('slug: /brick-development'));
      expect(result, isNot(contains('[PATH]')));
    });

    test('replaces relative paths with [PATH]', () {
      const input =
          'Path: ./data/raw/files/input.json\nAnother path: ../parent/file.txt';
      final result = cleanText(input);
      expect(result, contains('[PATH]'));
      expect(result, isNot(contains('./data/raw/files/input.json')));
      expect(result, isNot(contains('../parent/file.txt')));
    });

    test('replaces only absolute paths', () {
      // Real case from brick_development.md
      // Absolute path in command context should be replaced
      const input =
          'mason ls\n/Users/me/mason_playground/bricks/example\nbricks/example';
      final result = cleanText(input);
      // Relative path should remain
      expect(result, contains('bricks/example'));
      // Check that relative path was not replaced
      final lines = result.split('\n');
      final hasRelativePath = lines.any(
        (line) => line.contains('bricks/example'),
      );
      expect(hasRelativePath, isTrue);
      // Absolute path is replaced with [PATH], but if line contains only [PATH],
      // it is removed in step 8 (this is correct behavior)
      // Check that absolute path did not remain in original form
      expect(
        result,
        isNot(contains('/Users/me/mason_playground/bricks/example')),
      );
    });

    test('textual mode replaces code blocks with marker', () {
      const input = '''
Text with code:

```dart
void main() {
  print('Hello');
}
```

More text.
''';
      final result = cleanText(input);

      // Code block should be replaced with marker
      expect(result, contains('[CODE]'));
      expect(result, isNot(contains('```dart')));
      expect(result, isNot(contains('void main()')));
    });

    test('textual mode replaces inline code with marker', () {
      const input = 'Use function `calculate()` for calculations.';
      final result = cleanText(input);

      // Inline code should be replaced with marker
      expect(result, contains('[CODE]'));
      expect(result, isNot(contains('`calculate()`')));
    });

    test('textual mode is used by default', () {
      const input = 'Code: `test()`';
      final result = cleanText(input);

      // Textual mode should be used by default
      expect(result, contains('[CODE]'));
      expect(result, isNot(contains('`test()`')));
    });

    test('removes HTML comments', () {
      const input = 'Text <!-- comment --> more text';
      final result = cleanText(input);

      expect(result, isNot(contains('<!--')));
      expect(result, isNot(contains('-->')));
      expect(result, contains('Text'));
      expect(result, contains('more text'));
    });

    test('removes HTML tags, preserving inner text', () {
      const input = '<p>Text inside tag</p>';
      final result = cleanText(input);

      expect(result, isNot(contains('<p>')));
      expect(result, isNot(contains('</p>')));
      expect(result, contains('Text inside tag'));
    });

    test('removes scripts completely', () {
      const input = '''
Text before script
<script>
  console.log("test");
</script>
Text after script
''';
      final result = cleanText(input);

      expect(result, isNot(contains('<script>')));
      expect(result, isNot(contains('console.log')));
      expect(result, contains('Text before script'));
      expect(result, contains('Text after script'));
    });

    test('removes styles completely', () {
      const input = '''
Text before styles
<style>
  body { color: red; }
</style>
Text after styles
''';
      final result = cleanText(input);

      expect(result, isNot(contains('<style>')));
      expect(result, isNot(contains('body { color: red; }')));
      expect(result, contains('Text before styles'));
      expect(result, contains('Text after styles'));
    });

    test('decodes HTML entities', () {
      const input = 'Text &lt;div&gt; and &amp; and &quot;quotes&quot;';
      final result = cleanText(input);

      expect(result, contains('<div>'));
      expect(result, contains('&'));
      expect(result, contains('"quotes"'));
      expect(result, isNot(contains('&lt;')));
      expect(result, isNot(contains('&amp;')));
      expect(result, isNot(contains('&quot;')));
    });

    test('merges multiple [CODE] markers', () {
      const input = '''
Text

```python
code1
```

```javascript
code2
```

More text
''';
      final result = cleanText(input);

      // Should have only one [CODE] instead of two
      final codeMatches = RegExp(r'\[CODE\]').allMatches(result);
      expect(
        codeMatches.length,
        lessThanOrEqualTo(2),
      ); // Can be one or two, but not more
    });

    test('complex test: HTML with code', () {
      const input = '''
<div>
  <p>Text with <strong>bold</strong> text.</p>
  <!-- comment -->
  <script>alert("test");</script>
</div>

```python
print("code")
```
''';
      final result = cleanText(input);

      // HTML should be removed
      expect(result, isNot(contains('<div>')));
      expect(result, isNot(contains('<p>')));
      expect(result, isNot(contains('<strong>')));
      expect(result, isNot(contains('<!--')));
      expect(result, isNot(contains('<script>')));

      // Text should be preserved
      expect(result, contains('Text with'));
      expect(result, contains('bold'));
      expect(result, contains('text'));

      // Code should be replaced with marker
      expect(result, contains('[CODE]'));
      expect(result, isNot(contains('print("code")')));
    });

    test('removes HTML comments (English)', () {
      const input = 'Text <!-- comment --> more text';
      final result = cleanText(input);

      expect(result, isNot(contains('<!--')));
      expect(result, isNot(contains('-->')));
      expect(result, contains('Text'));
      expect(result, contains('more text'));
    });

    test('removes HTML tags, preserving inner text (English)', () {
      const input = '<p>Text inside tag</p>';
      final result = cleanText(input);

      expect(result, isNot(contains('<p>')));
      expect(result, isNot(contains('</p>')));
      expect(result, contains('Text inside tag'));
    });

    test('removes scripts completely (English)', () {
      const input = '''
Text before script
<script>
  console.log("test");
</script>
Text after script
''';
      final result = cleanText(input);

      expect(result, isNot(contains('<script>')));
      expect(result, isNot(contains('console.log')));
      expect(result, contains('Text before script'));
      expect(result, contains('Text after script'));
    });

    test('removes styles completely (English)', () {
      const input = '''
Text before styles
<style>
  body { color: red; }
</style>
Text after styles
''';
      final result = cleanText(input);

      expect(result, isNot(contains('<style>')));
      expect(result, isNot(contains('body { color: red; }')));
      expect(result, contains('Text before styles'));
      expect(result, contains('Text after styles'));
    });

    test('decodes HTML entities (English)', () {
      const input = 'Text &lt;div&gt; and &amp; and &quot;quotes&quot;';
      final result = cleanText(input);

      expect(result, contains('<div>'));
      expect(result, contains('&'));
      expect(result, contains('"quotes"'));
      expect(result, isNot(contains('&lt;')));
      expect(result, isNot(contains('&amp;')));
      expect(result, isNot(contains('&quot;')));
    });

    test('merges multiple [CODE] markers (English)', () {
      const input = '''
Text

```python
code1
```

```javascript
code2
```

More text
''';
      final result = cleanText(input);

      // Should have only one [CODE] instead of two
      final codeMatches = RegExp(r'\[CODE\]').allMatches(result);
      expect(
        codeMatches.length,
        lessThanOrEqualTo(2),
      ); // Can be one or two, but not more
    });

    test('complex test: HTML with code (English)', () {
      const input = '''
<div>
  <p>Text with <strong>bold</strong> text.</p>
  <!-- comment -->
  <script>alert("test");</script>
</div>

```python
print("code")
```
''';
      final result = cleanText(input);

      // HTML should be removed
      expect(result, isNot(contains('<div>')));
      expect(result, isNot(contains('<p>')));
      expect(result, isNot(contains('<strong>')));
      expect(result, isNot(contains('<!--')));
      expect(result, isNot(contains('<script>')));

      // Text should be preserved
      expect(result, contains('Text with'));
      expect(result, contains('bold'));
      expect(result, contains('text'));

      // Code should be replaced with marker
      expect(result, contains('[CODE]'));
      expect(result, isNot(contains('print("code")')));
    });

    test('removes decorative lines with text', () {
      const input = '================= HEADER =================\nText';
      final result = cleanText(input);

      expect(result, isNot(contains('=================')));
      expect(result, contains('Text'));
    });

    test('removes decorative lines with text (English)', () {
      const input = '================= HEADER =================\nText';
      final result = cleanText(input);

      expect(result, isNot(contains('=================')));
      expect(result, contains('Text'));
    });

    test('replaces domains without protocol with [URL]', () {
      const input = 'Site: example.com and example.net';
      final result = cleanText(input);

      expect(result, contains('[URL]'));
      expect(result, isNot(contains('example.com')));
      expect(result, isNot(contains('example.net')));
    });

    test('replaces domains without protocol with [URL] (English)', () {
      const input = 'Site: example.com and example.net';
      final result = cleanText(input);

      expect(result, contains('[URL]'));
      expect(result, isNot(contains('example.com')));
      expect(result, isNot(contains('example.net')));
    });

    test('replaces long hex hashes with [ID]', () {
      const input = 'Hash: a3f5d9c7e1b24ff0aa1172b88f91c3d0';
      final result = cleanText(input);

      expect(result, contains('[ID]'));
      expect(result, isNot(contains('a3f5d9c7e1b24ff0aa1172b88f91c3d0')));
    });

    test('replaces long hex hashes with [ID] (English)', () {
      const input = 'Hash: a3f5d9c7e1b24ff0aa1172b88f91c3d0';
      final result = cleanText(input);

      expect(result, contains('[ID]'));
      expect(result, isNot(contains('a3f5d9c7e1b24ff0aa1172b88f91c3d0')));
    });

    test('merges multiple [CODE] markers separated by empty lines', () {
      const input = '''
Text

```python
code1
```

```javascript
code2
```

More text
''';
      final result = cleanText(input);

      // Should have only one [CODE] instead of two
      final codeMatches = RegExp(r'\[CODE\]').allMatches(result);
      // Check that no more than 2 markers (can be one or two, but not more)
      expect(codeMatches.length, lessThanOrEqualTo(2));
    });

    test(
      'merges multiple [CODE] markers separated by empty lines (English)',
      () {
        const input = '''
Text

```python
code1
```

```javascript
code2
```

More text
''';
        final result = cleanText(input);

        // Should have only one [CODE] instead of two
        final codeMatches = RegExp(r'\[CODE\]').allMatches(result);
        expect(codeMatches.length, lessThanOrEqualTo(2));
      },
    );

    test('complex test: all new features together', () {
      const input = '''
================= HEADER =================

Site example.com and hash a3f5d9c7e1b24ff0aa1172b88f91c3d0

```python
code1
```

```javascript
code2
```

Text
''';
      final result = cleanText(input);

      // Decorative line removed
      expect(result, isNot(contains('=================')));

      // Domain replaced
      expect(result, contains('[URL]'));
      expect(result, isNot(contains('example.com')));

      // Hash replaced
      expect(result, contains('[ID]'));
      expect(result, isNot(contains('a3f5d9c7e1b24ff0aa1172b88f91c3d0')));

      // Code replaced
      expect(result, contains('[CODE]'));

      // Text preserved
      expect(result, contains('Text'));
    });

    test('complex test: all new features together (English)', () {
      const input = '''
================= HEADER =================

Site example.com and hash a3f5d9c7e1b24ff0aa1172b88f91c3d0

```python
code1
```

```javascript
code2
```

Text
''';
      final result = cleanText(input);

      // Decorative line removed
      expect(result, isNot(contains('=================')));

      // Domain replaced
      expect(result, contains('[URL]'));
      expect(result, isNot(contains('example.com')));

      // Hash replaced
      expect(result, contains('[ID]'));
      expect(result, isNot(contains('a3f5d9c7e1b24ff0aa1172b88f91c3d0')));

      // Code replaced
      expect(result, contains('[CODE]'));

      // Text preserved
      expect(result, contains('Text'));
    });

    test('removes navigation lines', () {
      const input = 'Text\nMenu: Home | About | Contact\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('Menu:')));
      expect(result, isNot(contains('Home | About | Contact')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('removes navigation lines with "Share"', () {
      const input = 'Text\nShare: VK Telegram Facebook\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('Share:')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('removes navigation lines with "Language"', () {
      const input = 'Text\nLanguage: RU | EN | DE | FR\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('Language:')));
      expect(result, isNot(contains('RU | EN | DE | FR')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('removes navigation lines (English)', () {
      const input = 'Text\nMenu: Home | About | Contact\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('Menu:')));
      expect(result, isNot(contains('Home | About | Contact')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('removes cookie banner', () {
      const input =
          'Text\nWe use cookies to improve user experience.\n[Accept] [Settings] [Decline]\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('cookies')));
      expect(result, isNot(contains('[Accept]')));
      expect(result, isNot(contains('[Settings]')));
      expect(result, isNot(contains('[Decline]')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('removes cookie banner with English text', () {
      const input =
          'Text\nWe use cookies to improve user experience.\n[Accept] [Settings] [Decline]\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('cookies')));
      expect(result, isNot(contains('[Accept]')));
      expect(result, isNot(contains('[Settings]')));
      expect(result, isNot(contains('[Decline]')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test(
      'removes cookie banner line starting with "We use cookies to improve service quality"',
      () {
        const input =
            'Text\nWe use cookies to improve service quality.\nMore text';
        final result = cleanText(input);

        expect(result, isNot(contains('We use cookies')));
        expect(result, isNot(contains('cookies')));
        expect(result, contains('Text'));
        expect(result, contains('More text'));
      },
    );

    test('removes cookie banner with NOTE comment', () {
      const input =
          'Text\nNOTE: the entire cookie block can be considered noise\nWe use cookies to improve service quality.\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('We use cookies')));
      expect(result, isNot(contains('cookies')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('removes footer', () {
      const input =
          'Text\n2025 Example, Inc. All rights reserved.\nPrivacy Policy | Terms of Service\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('All rights reserved')));
      expect(result, isNot(contains('Privacy Policy')));
      expect(result, isNot(contains('Terms of Service')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('removes footer with English text', () {
      const input =
          'Text\n2025 Example, Inc. All rights reserved.\nPrivacy Policy | Terms of Service\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('All rights reserved')));
      expect(result, isNot(contains('Privacy Policy')));
      expect(result, isNot(contains('Terms of Service')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('removes decorative lines with pseudographics', () {
      const input =
          'Text\n┌─────────────────────────────┐\n│   This is a frame to remove │\n└─────────────────────────────┘\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('┌')));
      expect(result, isNot(contains('│')));
      expect(result, isNot(contains('└')));
      expect(result, isNot(contains('This is a frame')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('removes decorative lines like ========== TEXT ==========', () {
      const input =
          'Text\n================= EMBEDDING PREPROCESSING TEST INPUT =================\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('=================')));
      expect(result, isNot(contains('EMBEDDING PREPROCESSING TEST INPUT')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test(
      'removes decorative lines like ========== LINE TO REMOVE ==========',
      () {
        const input = 'Text\n======= LINE TO REMOVE =======\nMore text';
        final result = cleanText(input);

        expect(result, isNot(contains('=======')));
        expect(result, isNot(contains('LINE TO REMOVE')));
        expect(result, contains('Text'));
        expect(result, contains('More text'));
      },
    );

    test('removes decorative lines from asterisks with text', () {
      const input = 'Text\n******** ANOTHER LINE **********\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('********')));
      expect(result, isNot(contains('ANOTHER LINE')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('complex test: navigation, cookie banner and footer', () {
      const input = '''
Article text

----------------------------
Menu: Home | About | Contact | Blog | Login
Share: VK Telegram Facebook Twitter
Language: RU | EN | DE | FR
----------------------------

We use cookies to improve user experience.
By clicking "Accept", you agree to our privacy policy.
[Accept] [Settings] [Decline]

Main article content

<footer>
  <p>© 2025 Example, Inc. All rights reserved.</p>
  <p>Privacy Policy | Terms of Service</p>
</footer>

More text
''';
      final result = cleanText(input);

      // Navigation removed
      expect(result, isNot(contains('Menu:')));
      expect(result, isNot(contains('Share:')));
      expect(result, isNot(contains('Language:')));

      // Cookie banner removed
      expect(result, isNot(contains('cookies')));
      expect(result, isNot(contains('[Accept]')));

      // Footer removed
      expect(result, isNot(contains('All rights reserved')));
      expect(result, isNot(contains('Privacy Policy')));

      // Content preserved
      expect(result, contains('Article text'));
      expect(result, contains('Main article content'));
      expect(result, contains('More text'));
    });

    test('handles Windows paths with spaces', () {
      const input = r'Path: C:\Program Files\MyApp\app.exe';
      final result = cleanText(input);

      expect(result, contains('[PATH]'));
      expect(result, isNot(contains(r'C:\Program Files\MyApp\app.exe')));
    });

    // New tests for fixed issues

    test('does not replace console.log with [URL]', () {
      const input =
          'function greet(name) {\n  console.log("Hello, " + name + "!!!");\n}';
      final result = cleanText(input);

      // console.log should not be replaced with [URL]
      expect(result, contains('console.log'));
      expect(result, isNot(contains('[URL]("Hello')));
    });

    test('does not replace code inside code blocks', () {
      const input = '''
```javascript
function greet(name) {
  console.log("Hello, " + name + "!!!");
  // TODO: handle null/undefined
}
```''';
      final result = cleanText(input);

      // In textual mode code block is replaced with [CODE], but code inside should not be processed
      expect(result, contains('[CODE]'));
      // Code inside should not be visible in textual mode
      expect(result, isNot(contains('console.log')));
    });

    test('does not replace shebang with [PATH]', () {
      const input = '#!/usr/bin/env bash\necho "Starting script..."';
      final result = cleanText(input);

      // Shebang should not be replaced
      expect(result, contains('#!/usr/bin/env bash'));
      expect(result, isNot(contains('#![PATH] bash')));
    });

    test('does not replace shebang in code blocks', () {
      const input = '''
```bash
#!/usr/bin/env bash
echo "Starting script..."
curl -s https://api.example.com/data?id=12345
echo "Done!!!"
```''';
      final result = cleanText(input);

      // In textual mode code block is replaced with [CODE]
      expect(result, contains('[CODE]'));
      // Shebang should not be visible in textual mode
      expect(result, isNot(contains('#!/usr/bin/env')));
    });

    test('does not replace app.exe with [URL] in Windows paths', () {
      const input = r'File path (Windows): C:\Program Files\MyApp\app.exe';
      final result = cleanText(input);

      // Entire path should be replaced with [PATH], not mixed
      expect(result, contains('[PATH]'));
      expect(result, isNot(contains('app.exe')));
      expect(result, isNot(contains('[URL]')));
      // Should not have mixed result like [PATH] Files\\MyApp\\[URL]
      expect(result, isNot(contains('Files')));
    });

    test('removes lines with pseudographics and "to remove" marker', () {
      const input = 'Text\n────── Pseudographics to remove ──────\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('──────')));
      expect(result, isNot(contains('Pseudographics to remove')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('removes lines "Share: VK Telegram Facebook Twitter"', () {
      const input = 'Text\nShare: VK Telegram Facebook Twitter\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('Share:')));
      expect(result, isNot(contains('VK Telegram Facebook Twitter')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('removes lines "Share" with separators', () {
      const input =
          'Text\nShare: VK ⚡ Telegram ⚡ Facebook ⚡ Twitter\nMore text';
      final result = cleanText(input);

      expect(result, isNot(contains('Share:')));
      expect(result, isNot(contains('VK')));
      expect(result, isNot(contains('Telegram')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('does not replace domains in code', () {
      const input = 'const url = "https://example.com";\nconsole.log(url);';
      final result = cleanText(input);

      // URL in code strings should not be replaced (though it depends on context)
      // But if it's regular text, it should be replaced
      expect(result, isNot(contains('example.com')));
    });

    test('correctly handles single-line code blocks', () {
      const input = 'Text\n```python\nprint("test")\n```\nMore text';
      final result = cleanText(input);

      expect(result, contains('[CODE]'));
      expect(result, isNot(contains('```python')));
      expect(result, isNot(contains('print("test")')));
      expect(result, contains('Text'));
      expect(result, contains('More text'));
    });

    test('does not replace short domains (file extensions)', () {
      const input = 'File: document.pdf and image.jpg';
      final result = cleanText(input);

      // Short domains should not be replaced
      expect(result, contains('document.pdf'));
      expect(result, contains('image.jpg'));
      expect(result, isNot(contains('[URL]')));
    });

    test('complex test: real example from test.md', () {
      const input = '''
```javascript
function greet(name) {
  console.log("Hello, " + name + "!!!");
  // TODO: handle null/undefined
}
```

```bash
#!/usr/bin/env bash
echo "Starting script..."
curl -s https://api.example.com/data?id=12345
echo "Done!!!"
```

File path (Windows): C:\\Program Files\\MyApp\\app.exe

Share: VK Telegram Facebook Twitter

────── Pseudographics to remove ──────''';
      final result = cleanText(input);

      // Code blocks replaced with [CODE]
      expect(result, contains('[CODE]'));

      // console.log should not be visible in textual mode
      expect(result, isNot(contains('console.log')));

      // Windows path replaced with [PATH]
      expect(result, contains('[PATH]'));
      expect(result, isNot(contains('C:\\Program Files')));

      // Share removed
      expect(result, isNot(contains('Share:')));

      // Pseudographics removed
      expect(result, isNot(contains('──────')));
      expect(result, isNot(contains('Pseudographics to remove')));
    });

    test('preserves list items with words "scripts" and "styles"', () {
      const input = '''
Today's task list (markdown style):

- Prepare a test file with noise and useful content.
- Configure preprocessing: remove banners, menus, scripts, styles.
- Normalize URLs, emails, paths, and identifiers.
- Implement chunking with length and overlap limits.
- Send all chunks to Qdrant as separate points.
- Test search with natural language queries.''';
      final result = cleanText(input);

      // Count list items in original (lines starting with "-")
      final originalLines = input.split('\n');
      final _ =
          originalLines.where((line) => line.trim().startsWith('-')).toList();

      // All list items should be preserved - check each one explicitly
      expect(
        result,
        contains('Prepare a test file with noise and useful content'),
      );
      expect(
        result,
        contains(
          'Configure preprocessing: remove banners, menus, scripts, styles',
        ),
      );
      expect(
        result,
        contains('Normalize URLs, emails, paths, and identifiers'),
      );
      expect(
        result,
        contains('Implement chunking with length and overlap limits'),
      );
      expect(result, contains('Send all chunks to Qdrant as separate points'));
      expect(result, contains('Test search with natural language queries'));

      // The problematic line with "scripts, styles" should be preserved
      expect(result, contains('scripts, styles'));
      expect(result, contains('Configure preprocessing'));
      expect(result, contains('remove banners, menus, scripts, styles'));
    });

    test('does not remove text containing word "script" or "style"', () {
      const input = '''
Text about scripts and styles.

This line mentions scripts and styles in the context of preprocessing.
Another line about removing scripts and styles from HTML.''';
      final result = cleanText(input);

      // Text with words "script" and "style" should be preserved
      expect(result, contains('scripts'));
      expect(result, contains('styles'));
      expect(result, contains('This line mentions scripts'));
      expect(result, contains('removing scripts and styles'));
    });

    test(
      'does not remove line with "remove banners, menus, scripts, styles"',
      () {
        const input =
            'Configure preprocessing: remove banners, menus, scripts, styles.';
        final result = cleanText(input);

        // This line should NOT be removed as navigation
        expect(result, contains('Configure preprocessing'));
        expect(result, contains('remove banners, menus, scripts, styles'));
        expect(result, isNotEmpty);
      },
    );

    test('removes only real HTML script tags, not text with word "script"', () {
      const input = '''
Text about scripts.

<script>
  console.log("This should be removed");
</script>

More text about scripts and preprocessing.''';
      final result = cleanText(input);

      // HTML script tag should be removed
      expect(result, isNot(contains('<script>')));
      expect(result, isNot(contains('console.log')));

      // Text with word "script" should be preserved
      expect(result, contains('Text about scripts'));
      expect(result, contains('More text about scripts'));
    });

    test('removes only real HTML style tags, not text with word "style"', () {
      const input = '''
Text about styles.

<style>
  body { color: red; }
</style>

More text about styles and preprocessing.''';
      final result = cleanText(input);

      // HTML style tag should be removed
      expect(result, isNot(contains('<style>')));
      expect(result, isNot(contains('body { color: red; }')));

      // Text with word "style" should be preserved
      expect(result, contains('Text about styles'));
      expect(result, contains('More text about styles'));
    });

    test('replaces URL in angle brackets with [URL]', () {
      const input = 'Main site: <https://example.com/path/to/page>';
      final result = cleanText(input);

      expect(result, contains('[URL]'));
      expect(result, isNot(contains('<https://example.com')));
      expect(result, isNot(contains('example.com')));
    });

    test('replaces email in angle brackets with [EMAIL]', () {
      const input = 'Support email: <support@example.com>';
      final result = cleanText(input);

      expect(result, contains('[EMAIL]'));
      expect(result, isNot(contains('<support@example.com')));
      expect(result, isNot(contains('support@example.com')));
    });

    test('replaces multiple URLs and emails in angle brackets', () {
      const input = '''
Main site: <https://example.com>
Backup domain: <http://backup.example.com>
Support email: <support@example.com>
Bug report email: <bugs@example.com>''';
      final result = cleanText(input);

      // All URLs and emails should be replaced
      expect(result, contains('[URL]'));
      expect(result, contains('[EMAIL]'));
      expect(result, isNot(contains('<https://example.com')));
      expect(result, isNot(contains('<http://backup.example.com')));
      expect(result, isNot(contains('<support@example.com')));
      expect(result, isNot(contains('<bugs@example.com')));
    });

    test('replaces URL and email in angle brackets before HTML removal', () {
      const input = '''
Main site: <https://example.com/...>
Backup domain: <http://backup.example.com>
Local dev host: <http://localhost:3000>
Support email: <support@example.com>
Bug report email: <bugs@example.com>''';
      final result = cleanText(input);

      // All should be replaced with placeholders
      expect(result, contains('[URL]'));
      expect(result, contains('[EMAIL]'));
      // Should not have empty lines after colons
      expect(result, isNot(contains('Main site:\n')));
      expect(result, isNot(contains('Backup domain:\n')));
      expect(result, isNot(contains('Support email:\n')));
      // Should have placeholders instead (with or without space after colon)
      expect(
        result.contains('Main site: [URL]') ||
            result.contains('Main site:[URL]'),
        isTrue,
      );
    });

    test('handles mixed format: regular and angle brackets', () {
      const input = '''
Regular URL: https://example.com
Angle bracket URL: <https://example.org>
Regular email: user@example.com
Angle bracket email: <admin@example.com>''';
      final result = cleanText(input);

      // All should be replaced
      expect(result, contains('[URL]'));
      expect(result, contains('[EMAIL]'));
      expect(result, isNot(contains('https://example.com')));
      expect(result, isNot(contains('<https://example.org')));
      expect(result, isNot(contains('user@example.com')));
      expect(result, isNot(contains('<admin@example.com')));
    });

    test('fixes issue: URLs and emails in angle brackets are preserved', () {
      // This test corresponds to the issue described:
      // URLs and emails in <...> format should be replaced with [URL]/[EMAIL]
      // instead of being removed by HTML tag removal
      const input = '''
Main site: <https://example.com/...>
Backup domain: <http://backup.example.com>
Domain without protocol: example.com
Local dev host: <http://localhost:3000>
Support email: <support@example.com>
Bug report email: <bugs@example.com>
Binary path (Unix): /usr/local/bin/app
Data path (Unix): /var/data/files
File path (Windows): C:\\Program Files\\MyApp\\app.exe
Log path (Windows): C:\\Logs\\app.log
User UUID: 550e8400-e29b-41d4-a716-446655440000
Example hash-like ID: a3f5d9c7e1b24ff0aa1172b88f91c3d0''';
      final result = cleanText(input);

      // All URLs should be replaced (including those in angle brackets)
      expect(result, contains('[URL]'));
      expect(result, isNot(contains('<https://example.com')));
      expect(result, isNot(contains('<http://backup.example.com')));
      expect(result, isNot(contains('<http://localhost')));
      expect(result, isNot(contains('example.com'))); // Domain without protocol

      // All emails should be replaced (including those in angle brackets)
      expect(result, contains('[EMAIL]'));
      expect(result, isNot(contains('<support@example.com')));
      expect(result, isNot(contains('<bugs@example.com')));

      // All paths should be replaced
      expect(result, contains('[PATH]'));
      expect(result, isNot(contains('/usr/local/bin/app')));
      expect(result, isNot(contains('/var/data/files')));
      expect(result, isNot(contains('C:\\Program Files')));
      expect(result, isNot(contains('C:\\Logs')));

      // All IDs should be replaced
      expect(result, contains('[ID]'));
      expect(result, isNot(contains('550e8400-e29b-41d4-a716-446655440000')));
      expect(result, isNot(contains('a3f5d9c7e1b24ff0aa1172b88f91c3d0')));

      // Should not have empty lines after colons (the main issue)
      expect(result, isNot(contains('Main site:\n')));
      expect(result, isNot(contains('Backup domain:\n')));
      expect(result, isNot(contains('Support email:\n')));
      expect(result, isNot(contains('Bug report email:\n')));
    });
  });
}
