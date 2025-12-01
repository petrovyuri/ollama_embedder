import 'package:ollama_embedder/services/text_preprocessor.dart';
import 'package:test/test.dart';

void main() {
  group('TextPreprocessor (Technical Mode)', () {
    test('technical mode preserves code blocks', () {
      const input = '''
Text with code:

```dart
void main() {
  print('Hello');
}
```

More text.
''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // Code block should be preserved
      expect(result, contains('```dart'));
      expect(result, contains('void main() {'));
      expect(result, contains("print('Hello');"));
      expect(result, isNot(contains('[CODE]')));
    });

    test('technical mode preserves inline code', () {
      const input = 'Use function `calculate()` for calculations.';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // Inline code should be preserved
      expect(result, contains('`calculate()`'));
      expect(result, isNot(contains('[CODE]')));
    });

    test('does not break code structure in technical mode', () {
      const input = '''
```rust
fn main() {
  println!("Hello, world!");
}
```''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // In technical mode code should be preserved completely
      expect(result, contains('```rust'));
      expect(result, contains('fn main() {'));
      expect(result, contains('println!("Hello, world!");'));
      expect(result, contains('}'));
      expect(result, contains('```'));
    });

    test('technical mode preserves code with URL', () {
      const input = '''
```javascript
function fetchData() {
  const url = "https://api.example.com/data";
  return fetch(url);
}
```''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // In technical mode code should be preserved completely, including URL
      expect(result, contains('```javascript'));
      expect(result, contains('https://api.example.com/data'));
      expect(result, contains('fetch(url)'));
      expect(result, isNot(contains('[URL]')));
    });

    test('technical mode preserves code with paths', () {
      const input = '''
```bash
#!/usr/bin/env bash
cd /home/user/projects
ls -la
```''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // In technical mode code should be preserved completely, including paths
      expect(result, contains('```bash'));
      expect(result, contains('#!/usr/bin/env bash'));
      expect(result, contains('/home/user/projects'));
      expect(result, isNot(contains('[PATH]')));
    });

    test('technical mode preserves code with Windows paths', () {
      const input = '''
```batch
cd C:\\Program Files\\MyApp
dir
```''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // In technical mode code should be preserved completely
      expect(result, contains('```batch'));
      expect(result, contains(r'C:\Program Files\MyApp'));
      expect(result, isNot(contains('[PATH]')));
    });

    test('technical mode preserves code with console.log', () {
      const input = '''
```javascript
function greet(name) {
  console.log("Hello, " + name + "!!!");
  // TODO: handle null/undefined
}
```''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // In technical mode code should be preserved completely
      expect(result, contains('```javascript'));
      expect(result, contains('console.log'));
      expect(result, contains('Hello, " + name + "!!!'));
      expect(result, isNot(contains('[URL]')));
    });

    test('technical mode processes text outside code blocks', () {
      const input = '''
Text with https://example.com link.

```dart
void main() {
  print('Hello');
}
```

More text with user@example.com email.
''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // Text outside code blocks should be processed
      expect(result, contains('[URL]'));
      expect(result, contains('[EMAIL]'));

      // Code should be preserved
      expect(result, contains('```dart'));
      expect(result, contains("print('Hello');"));
    });

    test('technical mode preserves code structure', () {
      const input = '''
```python
def calculate(a, b):
    """Calculates sum of two numbers."""
    result = a + b
    return result

if __name__ == "__main__":
    print(calculate(5, 3))
```''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // In technical mode code should be preserved completely with structure
      expect(result, contains('```python'));
      expect(result, contains('def calculate(a, b):'));
      expect(result, contains('"""Calculates sum of two numbers."""'));
      expect(result, contains('result = a + b'));
      expect(result, contains('return result'));
      expect(result, contains('if __name__ == "__main__":'));
      expect(result, contains('print(calculate(5, 3))'));
    });

    test('technical mode preserves multiline code blocks', () {
      const input = '''
Text before code

```rust
fn main() {
    println!("Hello, world!");
}
```

Text between blocks

```python
def hello():
    print("Hello")
```

Text after code
''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // Both code blocks should be preserved
      expect(result, contains('```rust'));
      expect(result, contains('fn main()'));
      expect(result, contains('```python'));
      expect(result, contains('def hello()'));

      // Text should be preserved
      expect(result, contains('Text before code'));
      expect(result, contains('Text between blocks'));
      expect(result, contains('Text after code'));
    });

    test('technical mode preserves inline code in text', () {
      const input =
          'Use functions `calculate()` and `process()` for calculations.';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // Inline code should be preserved
      expect(result, contains('`calculate()`'));
      expect(result, contains('`process()`'));
      expect(result, isNot(contains('[CODE]')));
    });

    test('technical mode processes HTML, but preserves code', () {
      const input = '''
<div>
  <p>Text with <strong>bold</strong> text.</p>
</div>

```python
print("code")
```

More text
''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // HTML should be removed
      expect(result, isNot(contains('<div>')));
      expect(result, isNot(contains('<p>')));

      // Text should be preserved
      expect(result, contains('Text with'));
      expect(result, contains('bold'));

      // Code should be preserved
      expect(result, contains('```python'));
      expect(result, contains('print("code")'));
    });

    test('technical mode preserves code with emojis in comments', () {
      const input = '''
```dart
// TODO: add error handling 🐛
void main() {
  print('Hello');
}
```''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // Code should be preserved, but emojis in comments may be removed
      expect(result, contains('```dart'));
      expect(result, contains('void main()'));
      expect(result, contains("print('Hello')"));
    });

    test('technical mode preserves code with UUID and hashes', () {
      const input = '''
```javascript
const userId = "550e8400-e29b-41d4-a716-446655440000";
const hash = "a3f5d9c7e1b24ff0aa1172b88f91c3d0";
```''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // In technical mode code should be preserved completely
      expect(result, contains('```javascript'));
      expect(result, contains('550e8400-e29b-41d4-a716-446655440000'));
      expect(result, contains('a3f5d9c7e1b24ff0aa1172b88f91c3d0'));
      expect(result, isNot(contains('[ID]')));
    });

    test('technical mode preserves code block formatting with line breaks', () {
      // This test ensures that code blocks preserve their original formatting
      // including line breaks, so code doesn't become one long line
      const input = '''
```python
def add(a: float, b: float) -> float:
    """Simple example function for testing.
    Here are comments, type annotations, and result output.
    """
    # TODO: add logging and error handling
    result = a + b  # addition result
    print("Result:", result)
    return result
```''';
      final result = cleanText(input, mode: TextProcessingMode.technical);

      // Code block should be preserved with all line breaks
      expect(result, contains('```python'));
      expect(result, contains('def add(a: float, b: float) -> float:'));
      expect(result, contains('"""Simple example function for testing.'));
      expect(result, contains('# TODO: add logging and error handling'));
      expect(result, contains('result = a + b  # addition result'));
      expect(result, contains('print("Result:", result)'));
      expect(result, contains('return result'));
      expect(result, contains('```'));

      // IMPORTANT: Code should NOT be on a single line
      // Check that there are line breaks between key parts
      final lines = result.split('\n');
      final codeBlockStart = lines.indexWhere(
        (line) => line.contains('```python'),
      );
      final codeBlockEnd = lines.indexWhere(
        (line) => line.contains('```') && line != lines[codeBlockStart],
      );

      if (codeBlockStart != -1 &&
          codeBlockEnd != -1 &&
          codeBlockEnd > codeBlockStart) {
        // Extract code block content (without markers)
        final codeContent =
            lines.sublist(codeBlockStart + 1, codeBlockEnd).join('\n');

        // Verify that code has multiple lines (not all in one line)
        expect(codeContent.split('\n').length, greaterThan(1));

        // Verify that function definition and return are on separate lines
        expect(codeContent, contains('def add'));
        expect(codeContent, contains('return result'));

        // Verify that the code structure is preserved
        // (def should be followed by newline, not immediately by return)
        final defIndex = codeContent.indexOf('def add');
        final returnIndex = codeContent.indexOf('return result');
        expect(returnIndex, greaterThan(defIndex));

        // There should be at least one newline between def and return
        final betweenDefAndReturn = codeContent.substring(
          defIndex,
          returnIndex,
        );
        expect(betweenDefAndReturn, contains('\n'));
      }
    });

    test(
      'technical mode preserves code block formatting - specific example from issue',
      () {
        // This test addresses the specific issue: code blocks should preserve line breaks
        // and not become one long line
        const input = '''
```python
def add(a: float, b: float) -> float:
    """Simple example function for testing. Here are comments, type annotations, and result output."""
    # TODO: add logging and error handling
    result = a + b  # addition result
    print("Result:", result)
    return result
```''';
        final result = cleanText(input, mode: TextProcessingMode.technical);

        // Extract the code block from result
        final codeBlockMatch = RegExp(
          r'```python\n([\s\S]*?)\n```',
        ).firstMatch(result);
        expect(
          codeBlockMatch,
          isNotNull,
          reason: 'Code block should be found in result',
        );

        if (codeBlockMatch != null) {
          final codeContent = codeBlockMatch.group(1)!;

          // CRITICAL: Code should NOT be on a single line
          // The code should have multiple lines separated by newlines
          final codeLines = codeContent.split('\n');
          expect(
            codeLines.length,
            greaterThan(1),
            reason:
                'Code block should have multiple lines, not be on a single line',
          );

          // Verify that each expected line exists
          expect(
            codeContent,
            contains('def add(a: float, b: float) -> float:'),
          );
          expect(
            codeContent,
            contains('# TODO: add logging and error handling'),
          );
          expect(codeContent, contains('result = a + b  # addition result'));
          expect(codeContent, contains('print("Result:", result)'));
          expect(codeContent, contains('return result'));

          // Verify that def and return are on different lines
          final defLineIndex = codeLines.indexWhere(
            (line) => line.contains('def add'),
          );
          final returnLineIndex = codeLines.indexWhere(
            (line) => line.contains('return result'),
          );
          expect(
            defLineIndex,
            isNot(equals(returnLineIndex)),
            reason: 'def and return should be on different lines',
          );
        }
      },
    );

    test(
      'technical mode preserves code block formatting - exact example from JSON',
      () {
        // This test uses the exact example from the issue description
        const input = '''
```python
def add(a: float, b: float) -> float:
    """Simple example function for testing.
    Here are comments, type annotations, and result output.
    """
    # TODO: add logging and error handling
    result = a + b  # addition result
    print("Result:", result)
    return result
```''';
        final result = cleanText(input, mode: TextProcessingMode.technical);

        // Extract the code block from result
        final codeBlockMatch = RegExp(
          r'```python\n([\s\S]*?)\n```',
        ).firstMatch(result);
        expect(
          codeBlockMatch,
          isNotNull,
          reason: 'Code block should be found in result',
        );

        if (codeBlockMatch != null) {
          final codeContent = codeBlockMatch.group(1)!;

          // CRITICAL: Code should NOT be on a single line
          // The code should have multiple lines separated by newlines
          final codeLines = codeContent.split('\n');
          expect(
            codeLines.length,
            greaterThan(1),
            reason:
                'Code block should have multiple lines, not be on a single line',
          );

          // Verify that the code structure is preserved exactly as in the input
          // Each line should be on a separate line
          expect(
            codeContent,
            contains('def add(a: float, b: float) -> float:'),
          );
          expect(
            codeContent,
            contains('"""Simple example function for testing.'),
          );
          expect(
            codeContent,
            contains('Here are comments, type annotations, and result output.'),
          );
          expect(
            codeContent,
            contains('# TODO: add logging and error handling'),
          );
          expect(codeContent, contains('result = a + b  # addition result'));
          expect(codeContent, contains('print("Result:", result)'));
          expect(codeContent, contains('return result'));

          // Verify that def and return are on different lines
          final defLineIndex = codeLines.indexWhere(
            (line) => line.contains('def add'),
          );
          final returnLineIndex = codeLines.indexWhere(
            (line) => line.contains('return result'),
          );
          expect(
            defLineIndex,
            isNot(equals(returnLineIndex)),
            reason: 'def and return should be on different lines',
          );

          // Verify that the docstring spans multiple lines
          final docstringStartIndex = codeLines.indexWhere(
            (line) => line.contains('"""Simple example'),
          );
          final docstringEndIndex = codeLines.indexWhere(
            (line) =>
                line.contains('"""') && line != codeLines[docstringStartIndex],
          );
          if (docstringStartIndex != -1 && docstringEndIndex != -1) {
            expect(
              docstringEndIndex,
              greaterThan(docstringStartIndex),
              reason: 'Docstring should span multiple lines',
            );
          }
        }
      },
    );
  });
}
