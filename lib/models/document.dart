/// Document model for saving to vector database
class Document {
  const Document({
    required this.id,
    required this.filePath,
    required this.content,
    required this.embedding,
    this.metadata = const {},
  });

  /// Unique identifier of the document
  final String id;

  /// File path of the document
  final String filePath;

  /// Content of the document
  final String content;

  /// Embedding of the document
  final List<double> embedding;

  /// Metadata of the document
  final Map<String, Object?> metadata;
}
