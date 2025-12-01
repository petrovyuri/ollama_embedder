import 'package:ollama_embedder/models/embedding_chunk.dart';
import 'package:test/test.dart';

void main() {
  group('EmbeddingChunk', () {
    test('creates chunk with correct fields', () {
      final chunk = const EmbeddingChunk(
        docId: 'test.md',
        chunkId: 0,
        cleanContent: 'Test content',
        vector: [0.1, 0.2, 0.3],
        metadata: {'source': 'test.md', 'lang': 'en'},
      );

      expect(chunk.docId, 'test.md');
      expect(chunk.chunkId, 0);
      expect(chunk.cleanContent, 'Test content');
      expect(chunk.vector, [0.1, 0.2, 0.3]);
      expect(chunk.metadata['source'], 'test.md');
      expect(chunk.metadata['lang'], 'en');
    });

    test('converts to JSON', () {
      final chunk = const EmbeddingChunk(
        docId: 'test.md',
        chunkId: 0,
        cleanContent: 'Test content',
        vector: [0.1, 0.2, 0.3],
        metadata: {
          'source': 'test.md',
          'section': 'intro',
          'lang': 'en',
          'type': 'text',
          'created_at': '2025-01-01T12:00:00.000Z',
        },
      );

      final json = chunk.toJson();

      expect(json['doc_id'], 'test.md');
      expect(json['chunk_id'], 0);
      expect(json['clean_content'], 'Test content');
      expect(json['vector'], [0.1, 0.2, 0.3]);
      expect(json['metadata'], isA<Map<String, dynamic>>());

      final metadata = json['metadata'] as Map<String, dynamic>;
      expect(metadata['source'], 'test.md');
      expect(metadata['section'], 'intro');
      expect(metadata['lang'], 'en');
      expect(metadata['type'], 'text');
      expect(metadata['created_at'], '2025-01-01T12:00:00.000Z');
    });

    test('creates from JSON', () {
      final json = {
        'doc_id': 'test.md',
        'chunk_id': 0,
        'clean_content': 'Test content',
        'vector': [0.1, 0.2, 0.3],
        'metadata': {
          'source': 'test.md',
          'section': 'intro',
          'lang': 'en',
          'type': 'text',
          'created_at': '2025-01-01T12:00:00.000Z',
        },
      };

      final chunk = EmbeddingChunk.fromJson(json);

      expect(chunk.docId, 'test.md');
      expect(chunk.chunkId, 0);
      expect(chunk.cleanContent, 'Test content');
      expect(chunk.vector, [0.1, 0.2, 0.3]);
      expect(chunk.metadata['source'], 'test.md');
      expect(chunk.metadata['section'], 'intro');
      expect(chunk.metadata['lang'], 'en');
      expect(chunk.metadata['type'], 'text');
      expect(chunk.metadata['created_at'], '2025-01-01T12:00:00.000Z');
    });

    test('works with empty metadata', () {
      final chunk = const EmbeddingChunk(
        docId: 'test.md',
        chunkId: 0,
        cleanContent: 'Content',
        vector: [0.1, 0.2],
      );

      final json = chunk.toJson();

      expect(json['doc_id'], 'test.md');
      expect(json['chunk_id'], 0);
      expect(json['clean_content'], 'Content');
      expect(json['vector'], [0.1, 0.2]);
      expect(json['metadata'], isA<Map<String, dynamic>>());
      expect((json['metadata'] as Map<String, dynamic>).isEmpty, isTrue);
    });

    test('circular JSON conversion works', () {
      final original = const EmbeddingChunk(
        docId: 'doc.md',
        chunkId: 5,
        cleanContent: 'Some content here',
        vector: [0.5, -0.3, 0.8, 0.1],
        metadata: {
          'source': 'doc.md',
          'section': 'code',
          'lang': 'en',
          'type': 'code',
          'created_at': '2025-11-28T19:05:58.822075',
        },
      );

      final json = original.toJson();
      final restored = EmbeddingChunk.fromJson(json);

      expect(restored.docId, original.docId);
      expect(restored.chunkId, original.chunkId);
      expect(restored.cleanContent, original.cleanContent);
      expect(restored.vector, original.vector);
      expect(restored.metadata, original.metadata);
    });
  });
}
