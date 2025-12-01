================= EMBEDDING & QDRANT TEST =================

🔥🔥🔥 Welcome to the new test file!!! 😎  

This file is needed only for testing:

- preprocessing (cleaning, normalization),
- chunking,
- writing to Qdrant.

------------------------------------------------

Menu:  Home | Docs | Pricing | Contact | Login
Language: RU | EN
Share: VK • Telegram • Twitter • Facebook
------------------------------------------------

We use cookies 🍪 to improve service quality.
By clicking "Accept", you agree to our privacy policy.
[Accept]   [Settings]   [Decline]

###### NOTE: the entire cookie block can be considered noise

------------------------------------------------

## Section 1. Introduction

This text is intended for testing the vectorization pipeline and subsequent loading into Qdrant.  
It contains various types of data: regular text in English, URLs, email addresses, file paths, and code snippets.  
It is important that after preprocessing the meaning of the text is preserved, but unnecessary interface elements, banners, useless social media links, and other visual noise disappear.  

This paragraph contains many words specifically so that the total length of the document is greater than one chunk.  
You can reuse this file for regression testing if you change the `MAX_CHARS` and `OVERLAP_CHARS` parameters in the chunking logic: this way you will see how the number of points in Qdrant changes, and you can verify that they are all correctly linked through `doc_id` and `chunk_id`.  
You can also verify that the embedding model adequately processes long paragraphs and does not break the meaning due to line breaks.

## Section 2. Links, email, paths and identifiers

Below is a block with various technical entities.  
After preprocessing, they should become placeholders `[URL]`, `[EMAIL]`, `[PATH]`, `[ID]` (if you configured the rules that way).

Main site: <https://example.com/docs?ref=embedding-test>  
Backup domain: <http://backup.example.org>  
Domain without protocol: my-service.net  
Local dev host: <http://localhost:8080/api/v1/status>  

Support email: <support@example.com>  
Bug report email: <bug-report+test@sub.domain.co.uk>  

Binary path (Unix): /usr/local/bin/my_test_app  
Data path (Unix): /var/lib/my_test_app/data/config.yaml  

File path (Windows): C:\Program Files\MyTestApp\app.exe  
Log path (Windows): D:\logs\my_test_app\2025-11-28.log  

User UUID: 123e4567-e89b-12d3-a456-426614174000  
Example hash-like ID: f3ac9d1b7e224d84b771cc1f9c3320a1  

These lines can be used to verify that:

1. Regular expressions don't break the rest of the text.
2. Replacements work the same in all sections.
3. Chunk structure doesn't break in Qdrant due to unexpected characters.

## Section 3. Lists and longer paragraphs

Today's task list (markdown style):

- Prepare a test file with noise and useful content.
- Configure preprocessing: remove banners, menus, scripts, styles.
- Normalize URLs, emails, paths, and identifiers.
- Implement chunking with length and overlap limits.
- Send all chunks to Qdrant as separate points.
- Test search with natural language queries.

Alternative list:

- Test search for phrase "Prepare a test file".
- Test search for word "UUID".
- Test search for word "bash" or "curl".
- Verify that code blocks are found when asking "example of add function".

Long paragraph for chunking test:  
This paragraph is specifically written to contain a lot of text and occupy a significant portion of a future chunk.  
It describes largely the same thing: we have a service that reads markdown files, cleans them of noise elements, splits them into logical pieces, calculates embeddings using the mxbai-embed-large model (or another compatible model) and sends the vector representation of each piece to Qdrant.  
Then, when a user asks a question, the service calculates the embedding for the query again, searches for the nearest vectors in Qdrant and returns the most relevant chunks with the original text.  
After that, you can build answers, highlight matches, or any other logic on top of these chunks.  
This paragraph is needed to actually verify how length-based splitting will work and whether chunks will be too small or too large.

## Section 4. HTML, scripts and styles

<!-- This HTML comment should be removed during cleaning -->

<script>
  console.log("This script is noise and should not appear in the final text.");
  alert("Another example of noise: popup windows, tracking, and more.");
</script>

<style>
  body { background: hotpink; }
  .banner { display: block; }
</style>

<div class="content">
  <h1>Useful header inside div</h1>
  <p>This paragraph is inside HTML tags &lt;div&gt; and &lt;p&gt;. Its meaning should be preserved after preprocessing.</p>
  <p>Inside there may be <strong>bold</strong> and <em>italic</em> text fragments, as well as
     links like <a href="https://example.com/qdrant">more about Qdrant</a>.</p>
</div>

<footer>
  <p>© 2025 Test Company. All rights reserved.</p>
  <p>Privacy Policy | Terms of Service</p>
</footer>

Pseudographics and frames (noise that can be removed entirely):

======= LINE TO REMOVE =======
******** ANOTHER LINE **********
────── Pseudographics to remove ──────
┌───────────────────────────────────┐
│    This is a test frame with text  │
└───────────────────────────────────┘

## Section 5. Code blocks

Below are several code blocks that need to be preserved as is, but should not be broken in the middle during chunking.

```python
def add(a: float, b: float) -> float:
    """
    Simple example function for testing.
    Here are comments, type annotations, and result output.
    """
    # TODO: add logging and error handling
    result = a + b  # addition result
    print("Result:", result)
    return result
```

## Section 6. Very Long Technical Scenario (RU + EN)

Below is an artificially complex scenario that simulates a fragment of project documentation for a large distributed system.  
It combines:

- detailed text descriptions,
- pseudocode,
- configuration tables,
- logs,
- JSON/YAML,
- mixing of Russian and English languages.

The goal is to verify how the CLI handles **very long and heterogeneous documents**, and whether the following processes work correctly:

- preprocessing (normalization, noise removal),
- chunking,
- embedding generation,
- writing to Qdrant,
- semantic search queries in different languages.

### 6.1. System Description

Consider a conditional service `embedding-gateway` that:

1. Accepts incoming HTTP requests with arbitrary text (markdown, HTML, plain text, mixed content).
2. Processes text through the `TextPreprocessor` pipeline:
   - removes banners, menus, footers, cookie notifications;
   - normalizes spaces, line breaks, hidden control characters;
   - replaces URL/EMAIL/PATH/ID with placeholders;
   - if necessary, truncates overly long sequences of characters without spaces.
3. Splits the result into chunks of fixed size `MAX_CHARS` with overlap `OVERLAP_CHARS`.
4. For each chunk, calculates embedding using the `mxbai-embed-large` model or similar.
5. Saves points to Qdrant with fields:
   - `doc_id` — document identifier;
   - `chunk_id` — sequential chunk number;
   - `source` — file name/path;
   - `meta` — additional attributes (language, document type, generation date, etc.).

It is important that when the file size increases (several hundred kilobytes or megabytes), the system:

- should not crash with `OutOfMemory`,
- should not lose chunks,
- should not "forget" relationships between `doc_id` and `chunk_id`,
- should maintain predictable processing time behavior (linear growth, without anomalous peaks).

### 6.2. Pipeline Pseudocode Example

```pseudo
function process_document(path):
    raw_text = read_file(path)

    if size_in_mb(raw_text) > MAX_ALLOWED_MB:
        log_warn("Input document is very large, processing may be slow.")

    preprocessed = TextPreprocessor.clean(raw_text)

    chunks = ChunkingService.split(
        text = preprocessed,
        max_chars = MAX_CHARS,
        overlap_chars = OVERLAP_CHARS,
    )

    for chunk in chunks:
        vector = EmbeddingService.embed(chunk.text)
        QdrantClient.upsert(
            collection = "docs",
            point_id = make_point_id(chunk),
            vector = vector,
            payload = {
                "doc_id": chunk.docId,
                "chunk_id": chunk.index,
                "source": path,
                "length": len(chunk.text),
            }
        )

    return len(chunks)
```

### 6.3. Configuration Table (for table parsing verification)

| Env        | MAX_CHARS | OVERLAP_CHARS | MODEL               | NOTES                                            |
|----------- |----------:|--------------:|---------------------|--------------------------------------------------|
| dev        |     1024  |           128 | mxbai-embed-large   | small chunks, fast tests                         |
| staging    |     2048  |           256 | mxbai-embed-large   | closer to production parameters                   |
| production |     4096  |           512 | mxbai-embed-large   | large chunks, query count optimization           |

This table is useful for verifying how the CLI and preprocessor handle markdown tables:  
- whether separators `|` break,  
- whether spaces and alignment are preserved,  
- whether the table remains readable after normalization.

### 6.4. JSON-конфигурация

```json
{
  "service": "embedding-gateway",
  "version": "1.2.3",
  "limits": {
    "max_file_size_mb": 50,
    "max_concurrent_jobs": 8,
    "timeout_seconds": 120
  },
  "qdrant": {
    "url": "http://localhost:6333",
    "collection": "docs",
    "vector_size": 1024
  },
  "logging": {
    "level": "INFO",
    "json": true
  }
}
```

The JSON block allows verification of:

- whether the curly brace structure is preserved,
- whether it is mistakenly removed as "noise",
- whether splitting behaves correctly: preferably, JSON should remain intact in one chunk.

### 6.5. Logs and Mixed Text

Below is an example of a long log file (heavily shortened, but still voluminous) to verify:

- filtering of repetitive lines,
- timestamp normalization,
- correct operation of regular expressions:

```text
2025-12-01T10:00:00.001Z INFO  [embedding-gateway] Starting processing job_id=JOB-001 doc_id=DOC-TECH-BIG-001
2025-12-01T10:00:00.123Z INFO  [preprocessor] Original size=3.2MB after_clean=2.7MB removed_noise_ratio=0.156
2025-12-01T10:00:00.456Z INFO  [chunking] chunks=48 max_chars=4096 overlap_chars=512
2025-12-01T10:00:01.001Z INFO  [embedding] model=mxbai-embed-large batch_size=8
2025-12-01T10:00:02.345Z INFO  [qdrant] upserted_points=48 collection=docs
2025-12-01T10:00:02.678Z INFO  [embedding-gateway] Finished processing job_id=JOB-001 duration_ms=2677 status=SUCCESS
```

Then let's add a bit more "chatter" in Russian:

> In a real system, there can be a lot of logs, and they will contain both useful debugging information and noise: repetitive lines, metrics, technical identifiers, internal error codes.  
> It is important to be able to either completely exclude logs from vectorization, or clearly separate them by type, so as not to accidentally mix technical noise with user documentation.

### 6.6. Long Coherent Text for Size Limit Verification

Finally, let's add several long paragraphs that are semantically related but take up a lot of space. This simulates a documentation chapter or a large article.

First paragraph:  
A document vectorization system must reliably process texts that significantly exceed the sizes typically used in simple examples. In real life, technical specifications, SLA documents, legal agreements, internal regulations, and research reports can span dozens or hundreds of pages. It is important not only to correctly calculate embeddings for each fragment, but also to preserve logical integrity: user questions should lead to finding exactly those fragments that contain term definitions, algorithm descriptions, metric calculation formulas, or fault tolerance requirements.

Second paragraph:  
When designing a CLI tool for vectorization, it is necessary to consider limitations on memory, time, and request size to the model. Some models have a maximum input length in tokens; if a document is too large, it must be split before calling the model, which means moving part of the splitting logic outside the ML system itself. In addition, it is worth providing a "streaming" processing mode, where the file is read in parts, so as not to load all content entirely into memory. This is especially relevant for large PDFs automatically converted to text, or for logs that grow in real time.

Third paragraph:  
Finally, it is important to test system behavior at boundary values: a file exactly at `MAX_ALLOWED_MB`, a file slightly above this threshold, a huge number of very small chunks, absence of line breaks, presence of invalid characters, rare languages, and mixed alphabets (Latin, Cyrillic, hieroglyphs). Such a "stress test" ensures that the CLI not only works on carefully prepared demo examples, but also withstands real, "dirty" data from production.
