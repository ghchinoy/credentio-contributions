# ADR 0003: Delegate C-ABI Media Type Sniffing to Upstream `CreateCoreMediaTypeAssessor()`

* **Status:** Accepted
* **Date:** 2026-12-07
* **Baseline:** Google Credentio commit `0397e7fa16e442291f5f1068e2dfce7bf181e794` (`v0.3.0`)

---

## Context

In `v0.2.x`, `native/credentio_c.cc` maintained a custom 32-byte `SniffMediaType(riegeli::Reader&)` helper to detect container formats when callers passed `NULL` for `media_type` or supplied misnamed files (such as MPEG audio saved with a `.wav` extension).

That 32-byte prefix heuristic had several limits:
1. **OOXML vs. Generic ZIP:** Looking only at the leading `PK\x03\x04` signature could not distinguish `.docx`, `.pptx`, and `.xlsx` OOXML containers from arbitrary `.zip` archives on in-memory byte buffers (`cr_validate_bytes`, `cr_sign_bytes`).
2. **DNG / TIFF and ID3-Prefixed Streams:** A 32-byte window could not inspect DNG tags inside TIFF files or look past an ID3v2 header to distinguish an ID3-prefixed FLAC stream from MP3, nor recognize raw MPEG Layer III sync headers without an ID3 tag.
3. **Drift Against Upstream Assessors:** Whenever upstream Google Credentio added new ISOBMFF brands or tightened format detection, the manual table in `native/credentio_c.cc` lagged behind.

Upstream Credentio commit `0397e7f` introduced `credentio::CreateCoreMediaTypeAssessor()` (`formats/core_media_type_assessor.h`, `utils/media_type_assessor.h`), which runs non-consuming Riegeli reads across all 9 format assessors (`Jpeg`, `Png`, `Gif`, `Pdf`, `Riff`, `Id3`, `Zip`, `Tiff`, and `Bmff`), including scanning ZIP local headers and Central Directory entries (`word/`, `ppt/`, `xl/`) to return exact OOXML MIME types.

---

## Decision

Replace the manual 32-byte `SniffMediaType()` implementation in `native/credentio_c.cc` with a thread-safe function-local static `credentio::MediaTypeAssessor` initialized via `credentio::CreateCoreMediaTypeAssessor()`:

1. Link `//formats:core_media_type_assessor` and `//utils:media_type_assessor` in `native/BUILD` and both inline `BUILD` definitions inside `scripts/build-wasm.sh`.
2. Preserve the `ValidateReaderAndGenerateCrJson()` guard that passes `std::nullopt` when a caller explicitly supplies `"application/zip"`, so external callers remain backward-compatible.
3. Keep `credentio::MediaType(file_path)` as a filename-extension fallback in `cr_validate_file()` and `cr_sign_file()` when `SniffMediaType()` returns `std::nullopt`.
4. Track `formats/core_media_type_assessor.h` and `utils/media_type_assessor.h` as direct C-ABI headers in `scripts/analyze-credentio-upstream.sh`.

---

## Consequences

### Positive
- **In-memory OOXML detection:** `cr_validate_bytes()` and `cr_sign_bytes()` automatically resolve `.docx`, `.pptx`, and `.xlsx` MIME types from raw byte buffers without filename hints.
- **Full format parity:** Gains upstream DNG tag detection, raw MPEG Layer III frame sync detection, ID3v2-prefixed FLAC detection, and expanded ISOBMFF brand recognition automatically.
- **Lower maintenance surface:** Removes ~80 lines of duplicate magic-byte parsing from `native/credentio_c.cc`.

### Trade-offs
- **Binary size:** Negligible increase because all 9 format assessors are already linked transitively via `//validator:asset_validator_impl` and `//formats:core_registry`.
- **Direct header dependency:** Adds two upstream headers (`formats/core_media_type_assessor.h`, `utils/media_type_assessor.h`) to the C-ABI surface monitored by `make analyze-drift`.
