/// Universal model for representing a chunk with embedding
class EmbeddingChunk {
  /// Creates a chunk from JSON
  factory EmbeddingChunk.fromJson(Map<String, Object?> json) {
    return EmbeddingChunk(
      docId: json['doc_id'] as String,
      chunkId: json['chunk_id'] as int,
      cleanContent: json['clean_content'] as String,
      vector: (json['vector'] as List).cast<double>(),
      metadata: json['metadata'] as Map<String, Object?>? ?? {},
    );
  }

  const EmbeddingChunk({
    required this.docId,
    required this.chunkId,
    required this.cleanContent,
    required this.vector,
    this.metadata = const {},
  });

  /// Unique identifier of the document
  final String docId;

  /// Sequential chunk number in the document (0, 1, 2, ...)
  final int chunkId;

  /// Cleaned content of the chunk
  final String cleanContent;

  /// Embedding vector
  final List<double> vector;

  /// Metadata (source, section, lang, type, created_at and etc.)
  final Map<String, Object?> metadata;

  /// Converts chunk to JSON
  Map<String, dynamic> toJson() {
    return {
      'doc_id': docId,
      'chunk_id': chunkId,
      'clean_content': cleanContent,
      'vector': vector,
      'metadata': metadata,
    };
  }
}
