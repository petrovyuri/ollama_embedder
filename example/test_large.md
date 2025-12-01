================= EMBEDDING & QDRANT LARGE FILE STRESS TEST =================

This file is intentionally large and conceptually complex.  
It is designed to stress‑test the CLI end‑to‑end:

- preprocessing and noise removal,
- normalization of different entities (URLs, emails, paths, IDs),
- markdown parsing (headings, lists, tables, code blocks, quotes),
- long‑text chunking with overlap,
- embedding generation,
- Qdrant persistence and querying.

The content below mixes:

- architecture documentation,
- pseudo‑code,
- configuration examples (JSON/YAML),
- log excerpts,
- long narrative sections,
- semi‑structured tables.

You can use this file to verify **size limits** for:

- maximum accepted file size,
- maximum processed tokens per chunk,
- total number of chunks produced,
- performance degradation on long documents.

----------------------------------------------------------------------

## 1. High‑level system overview

The `embedding-gateway` service is responsible for converting heterogeneous textual content into vector representations stored in Qdrant.  
Typical document sources include:

- API documentation rendered as HTML or Markdown;
- long technical design documents (TDD, ADRs);
- incident post‑mortems and RCA reports;
- logs and telemetry excerpts;
- ad‑hoc notes created by engineers.

In a production deployment, document sizes may vary from a few kilobytes to tens of megabytes.  
The goal of this stress test is to ensure that **even very large files**:

1. do not crash the CLI;
2. do not produce inconsistent chunk indices;
3. do not lose the relationship between `doc_id` and `chunk_id`;
4. remain searchable via semantic queries (e.g. "How does retry backoff work?").

Key components involved:

- `TextPreprocessor` — cleans and normalizes raw input;
- `ChunkingService` — splits text into overlapping segments;
- `EmbeddingService` — talks to the embedding model (e.g. `mxbai-embed-large`);
- `EmbeddingProcessor` — orchestrates the pipeline and writes to Qdrant.

----------------------------------------------------------------------

## 2. Mixed technical entities

Below is a block with various technical entities that may be normalized by the preprocessor.

### 2.1 URLs

Primary docs: <https://docs.example.com/platform/embedding?ref=cli-large-test>  
Legacy portal: <http://legacy.example.org/docs>  
Service without protocol: analytics.internal.local  
Local admin panel: <http://localhost:9090/admin/ui>  
Qdrant dashboard: <http://localhost:6333/dashboard>  

### 2.2 Emails

Support: <support@example.com>  
On‑call SRE: <oncall+sre@ops.example.net>  
Security contact: <security-alerts@security.example.org>  

### 2.3 Paths and identifiers

Unix binary path: /usr/local/bin/embedding-gateway  
Config path: /etc/embedding-gateway/config.yaml  
Log dir: /var/log/embedding-gateway/2025/12/  

Windows binary path: C:\Program Files\EmbeddingGateway\gateway.exe  
Windows log path: D:\logs\embedding-gateway\2025-12-01\service.log  

User UUID: 4b8a6d10-9e34-4a5b-8e9d-91ac0c99b001  
Correlation ID: CORR-2025-12-01T10-00-00Z-001  
Example hash: 9a5b6c2d98ff41a0b1f3d2c4e7a9b0c1  

These entities are useful to validate:

1. that regex‑based replacements do not damage surrounding text;
2. that placeholders (e.g. `[URL]`, `[EMAIL]`, `[PATH]`, `[ID]`) are applied consistently;
3. that Qdrant payloads remain valid even when many technical tokens are present.

----------------------------------------------------------------------

## 3. Long lists and dense paragraphs

### 3.1 Checklist for a robust embedding CLI

- Ensure the CLI can read files of at least several megabytes without crashing.
- Provide clear error messages when file size exceeds configured limits.
- Normalize different newline conventions (`\n`, `\r\n`) to a single standard.
- Strip leading/trailing whitespace while preserving intentional blank lines.
- Remove obvious navigation menus, cookie banners, and repetitive boilerplate.
- Preserve semantic structure: headings, lists, bullet points and code blocks.
- Avoid splitting code blocks or tables across chunks whenever possible.
- Make chunk sizes and overlap configurable via CLI flags or config file.
- Tag each chunk with stable identifiers (`doc_id`, `chunk_id`, source path).
- Implement idempotent writes into Qdrant (safe re‑runs with the same doc).

### 3.2 Dense paragraph for chunking behavior

This paragraph is intentionally long and somewhat repetitive to test how the chunking strategy reacts to dense, information‑rich text. The embedding CLI should be able to handle situations where a single logical section far exceeds the configured `MAX_CHARS` value, forcing it to create multiple overlapping chunks that still preserve context. When a user later asks a question such as "How is idempotency ensured when writing to Qdrant?" the search should return chunks that contain both the explanation of idempotent operations and the relevant configuration parameters. This ensures that semantic retrieval quality remains high even when working with large, monotonous text blocks that do not contain many natural paragraph breaks.

----------------------------------------------------------------------

## 4. HTML‑like fragments, scripts and styles

```html
<!-- This HTML snippet simulates a fragment copied from a web UI -->
<!DOCTYPE html>
<html lang="en">
  <head>
    <title>Embedding Gateway Admin</title>
    <script>
      console.log("Tracking script that should be removed by preprocessing.");
    </script>
    <style>
      .banner { display: block; background: #ff00ff; }
      .noise  { font-size: 0.8rem; color: #888; }
    </style>
  </head>
  <body>
    <div class="banner">
      <p>Subscribe to our newsletter to get more AI content!</p>
    </div>
    <div id="app">
      <h1>Embedding Gateway Admin Panel</h1>
      <p>This content is mostly useful and should probably survive preprocessing.</p>
      <a href="https://docs.example.com/platform/embedding">Embedding docs</a>
    </div>
    <footer class="noise">
      <p>© 2025 Example Corp. All rights reserved.</p>
      <p>Privacy · Terms · Cookies</p>
    </footer>
  </body>
</html>
```

The preprocessor is expected to:

- strip `<script>` and `<style>` blocks entirely,
- optionally remove header/footer banners,
- keep the meaningful text inside `<body>` if configured that way,
- normalize HTML entities into plain text.

----------------------------------------------------------------------

## 5. Code blocks that should stay intact

### 5.1 Python example

```python
import logging
from typing import List

log = logging.getLogger(__name__)


def process_chunks(chunks: List[str]) -> None:
    """
    Example function that iterates over chunks and pretends to send them
    to an embedding API. This is only used for testing how code blocks
    are preserved during preprocessing and chunking.
    """
    for idx, chunk in enumerate(chunks):
        log.info("Processing chunk %d (length=%d)", idx, len(chunk))
        # In a real system we would call EmbeddingService.embed(chunk)
        # and then push the resulting vector + payload into Qdrant.
```

### 5.2 Pseudo‑code for the CLI workflow

```text
cli embedding \
  --input source/test_large_en.md \
  --collection docs_large_test \
  --max-chars 4096 \
  --overlap-chars 512 \
  --model mxbai-embed-large \
  --language en \
  --dry-run=false
```

This pseudo‑command can be adapted to your real CLI to test performance and memory usage.

----------------------------------------------------------------------

## 6. Configuration examples (JSON/YAML)

### 6.1 JSON

```json
{
  "service": "embedding-gateway",
  "environment": "production",
  "limits": {
    "max_file_size_mb": 100,
    "max_concurrent_jobs": 16,
    "max_chunks_per_document": 2000,
    "chunk": {
      "max_chars": 4096,
      "overlap_chars": 512
    }
  },
  "qdrant": {
    "url": "http://localhost:6333",
    "collection": "docs_large_test",
    "vector_size": 1024,
    "distance": "cosine"
  },
  "logging": {
    "level": "INFO",
    "json": true
  }
}
```

### 6.2 YAML

```yaml
service: embedding-gateway
environment: staging
limits:
  max_file_size_mb: 50
  max_concurrent_jobs: 8
  chunk:
    max_chars: 2048
    overlap_chars: 256
qdrant:
  url: http://localhost:6333
  collection: docs_large_test
  vector_size: 1024
  distance: cosine
logging:
  level: DEBUG
  json: false
```

These configuration snippets help verify that structured data is not broken by preprocessing and that chunking does not cut them in half unnecessarily.

----------------------------------------------------------------------

## 7. Log excerpts

```text
2025-12-01T10:00:00.001Z INFO  [embedding-gateway] Starting job job_id=LG-001 doc_id=DOC-LARGE-EN-001
2025-12-01T10:00:00.120Z INFO  [reader] Loaded file path=source/test_large_en.md size_bytes=5242880
2025-12-01T10:00:00.350Z INFO  [preprocessor] before=5.0MB after=4.2MB removed_noise_ratio=0.16
2025-12-01T10:00:00.780Z INFO  [chunking] chunks=120 max_chars=4096 overlap_chars=512
2025-12-01T10:00:02.100Z INFO  [embedding] model=mxbai-embed-large batch_size=16
2025-12-01T10:00:04.450Z INFO  [qdrant] upserted_points=120 collection=docs_large_test
2025-12-01T10:00:04.800Z INFO  [embedding-gateway] Finished job job_id=LG-001 duration_ms=4800 status=SUCCESS
```

You can extend this section by duplicating or slightly modifying lines to simulate very long logs and check whether you want to keep or drop them in your vectorization pipeline.

----------------------------------------------------------------------

## 8. Very long narrative section (for upper‑bound tests)

The following paragraphs are intentionally verbose. They provide a realistic scenario where a single document contains a mixture of architectural rationale, operational constraints, and human‑readable explanations that may span many pages. While this file is not actually megabytes in size, you can duplicate these paragraphs as needed to create arbitrarily large test inputs.

First paragraph:  
The document vectorization system should remain stable and predictable when facing documents that exceed typical example sizes by one or two orders of magnitude. In real‑world scenarios, organizations accumulate extensive internal documentation describing legacy systems, transitional architectures, and future roadmaps. These documents can be noisy, inconsistent, and partially outdated, yet they often contain valuable insights that engineers rely on when making decisions. A robust CLI must be capable of extracting useful semantic representations from such material without requiring manual cleanup for each file.

Second paragraph:  
From a performance perspective, it is important that the CLI exhibits approximately linear scaling with respect to document size. If the processing time suddenly jumps due to pathological regular expressions, inefficient data structures, or unbounded buffering, large‑scale batch ingestion will become impractical. Therefore, this stress‑test file encourages you to profile CPU usage, memory allocation, and I/O behavior under heavier loads. By adjusting configuration parameters such as `max_file_size_mb`, `max_concurrent_jobs`, and `chunk.max_chars`, you can explore different trade‑offs between throughput, latency, and resource consumption.

Third paragraph:  
Finally, semantic quality must not be overlooked. Even if the CLI is fast and resource‑efficient, it will not be useful if query results become irrelevant as documents grow larger. Good chunking strategies preserve local coherence while ensuring that related information is not scattered across too many tiny fragments. When testing with this file, try queries like "How does the system handle oversized files?", "What are the recommended chunk sizes?", or "How is idempotency in Qdrant writes achieved?". If the retrieved chunks contain the right explanations and configuration examples, your pipeline is likely configured correctly.

----------------------------------------------------------------------

End of `test_large_en.md`.  
You can safely append more copies of sections 3–8 if you need to increase the file size for additional stress testing.


