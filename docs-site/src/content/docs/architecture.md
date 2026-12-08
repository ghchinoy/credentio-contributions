---
title: C-ABI Architecture
description: Deep dive into the FFI bridge, memory management, and monolithic shared library compilation.
---

Google Credentio is authored in C++20. To provide seamless bindings for Python, Go, Swift, and WebAssembly without binding directly to C++ standard library templates, Protocol Buffers, or Abseil data structures, this project implements an intermediate `extern "C"` Application Binary Interface (C-ABI).

---

## 1. The C-ABI Interface (`native/credentio_c.h`)

The C-ABI exposes opaque pointer handles for both validation (`cr_validator`) and signing (`cr_signer`):

```c
typedef struct cr_validator cr_validator;
typedef struct cr_signer cr_signer;

CR_EXPORT cr_validator* cr_validator_create(
    const char* claim_signer_trust_pem,
    const char* tsa_trust_pem,
    int skip_trust_checks);

CR_EXPORT void cr_validator_free(cr_validator* validator);

CR_EXPORT char* cr_validate_file(
    cr_validator* validator,
    const char* file_path,
    const char* media_type,
    int* out_status);

CR_EXPORT char* cr_validate_bytes(
    cr_validator* validator,
    const uint8_t* bytes,
    size_t count,
    const char* media_type,
    int* out_status);

CR_EXPORT cr_signer* cr_signer_create(
    const char* claim_signer_key_pem,
    const char* claim_signer_cert_pem,
    const char* tsa_key_pem,
    const char* tsa_cert_pem,
    const char* generator_name,
    const char* generator_version);

CR_EXPORT void cr_signer_free(cr_signer* signer);

CR_EXPORT int cr_sign_file(
    cr_signer* signer,
    const char* input_path,
    const char* output_path,
    const char* media_type,
    const char* digital_source_type,
    const char* custom_assertions_json);

CR_EXPORT uint8_t* cr_sign_bytes(
    cr_signer* signer,
    const uint8_t* bytes,
    size_t count,
    const char* media_type,
    const char* digital_source_type,
    const char* custom_assertions_json,
    size_t* out_size,
    int* out_status);

CR_EXPORT const char* cr_last_error(cr_validator* validator);
CR_EXPORT double cr_last_internal_seconds(cr_validator* validator);
CR_EXPORT const char* cr_signer_last_error(cr_signer* signer);
CR_EXPORT double cr_signer_last_internal_seconds(cr_signer* signer);
CR_EXPORT void cr_string_free(char* str);
CR_EXPORT void cr_bytes_free(uint8_t* bytes);
CR_EXPORT const char* cr_version(void);
```

---

## 2. Memory Ownership & Safety Rules

1. **Validator Handle:** Managed via `cr_validator_create` and freed via `cr_validator_free`.
   - In Python, `Validator.__exit__` or `__del__` invokes `cr_validator_free`.
   - In Go, `Validator.Close()` invokes `C.cr_validator_free`.
2. **Result String Allocation:** `cr_validate_file` and `cr_validate_bytes` return heap-allocated `malloc()` strings containing UTF-8 formatted crJSON.
   - The caller copies the string into Python/Go memory space, then immediately invokes `cr_string_free(ptr)`.
3. **Error Strings:** `cr_last_error` returns a `const char*` pointer into internal C++ `std::string` memory that remains valid until the next method invocation on that validator.

---

## 3. High-Resolution Core Timing

To enable fair benchmarking against other validators, the C-ABI measures engine-internal execution time using monotonic clocks:

```cpp
const auto start_time = std::chrono::high_resolution_clock::now();
const auto result_status = v->validator->Validate(reader, media_type_opt);
const auto end_time = std::chrono::high_resolution_clock::now();

const std::chrono::duration<double> diff = end_time - start_time;
v->last_internal_seconds = diff.count();

absl::StatusOr<nlohmann::json> crjson =
    credentio::ConvertToCrJson(*validation_result);
```

Because `credentio::ValidationResult` retains the extracted `manifest_store_bytes()` directly during `Validate()`, `ConvertToCrJson(*validation_result)` serializes the crJSON payload in a single pass without re-seeking or re-parsing the asset stream. This isolates raw C++ cryptographic validation time from file I/O, language runtime overhead, and garbage collection pauses.

---

## 4. Container Sniffing & Format Resolution

Google Credentio relies on format extractors (such as `Id3Extractor` for MPEG/FLAC audio, `RiffExtractor` for WAV/WebP, `ZipExtractor` for OOXML documents, and `BmffExtractor` for MP4/ISOBMFF). When an asset is named with a mismatched extension (for example, an MP3 stream saved with a `.wav` extension) or passed as an in-memory byte buffer without a filename, relying only on file extension causes extractor dispatch to fail.

As of `v0.3.0`, `native/credentio_c.cc` delegates container detection to upstream `credentio::CreateCoreMediaTypeAssessor()` (see [ADR-0003](https://github.com/ghchinoy/credentio-contributions/blob/main/docs/adr/0003-core-media-type-assessor.md)):
- Runs non-consuming Riegeli reads across all nine upstream format assessors (`Jpeg`, `Png`, `Gif`, `Pdf`, `Riff`, `Id3`, `Zip`, `Tiff`, and `Bmff`).
- Scans ZIP local headers and the Central Directory (`word/`, `ppt/`, `xl/`) to distinguish `.docx`, `.pptx`, and `.xlsx` OOXML archives from generic `.zip` files on raw byte buffers.
- Recognizes raw MPEG Layer III sync headers, ID3v2-prefixed MP3 and FLAC streams, DNG tags inside TIFF files, RIFF (`WAVE`, `WEBP`, `AVI `), and expanded ISOBMFF brands (`mp4`, `mov`, `heic`, `avif`, `m4a`).
- Falls back to `credentio::MediaType(file_path)` when reading files on disk whose leading bytes do not match a core assessor.

---

## 5. Monolithic Shared Library Compilation

The Bazel build target:

```python
cc_binary(
    name = "libcredentio_c",
    deps = [":credentio_c"],
    linkshared = True,
)
```

By specifying `linkshared = True` and setting `alwayslink = True` on `credentio_c`, Bazel's linker automatically pulls in and resolves all transitive static dependencies:
- **BoringSSL:** Cryptographic primitives and X.509 parsing
- **Google Tink:** Digital signature verification
- **Riegeli:** Zero-copy backwards-seeking I/O readers
- **Abseil & Protobuf:** Core data structures and message serialization
- **nlohmann_json:** JSON construction and dumping

The resulting `libcredentio_c.dylib` (macOS) or `libcredentio_c.so` (Linux) is completely self-contained and requires no external C++ runtime dependencies beyond `libc++`.

---

## 6. WebAssembly & Emscripten Compilation

For web browsers, web workers, Node.js, and edge runtimes, `scripts/build-wasm.sh` compiles `native/credentio_c.cc` into WebAssembly using Emscripten (`em++`):

```bash
em++ -O3 -std=c++20 \
  -sMODULARIZE=1 -sEXPORT_ES6=1 \
  -sALLOW_MEMORY_GROWTH=1 \
  -sEXPORTED_FUNCTIONS="['_cr_validator_create','_cr_validator_free','_cr_validate_file','_cr_validate_bytes','_cr_last_error','_cr_last_internal_seconds','_cr_signer_create','_cr_signer_free','_cr_sign_file','_cr_sign_bytes','_cr_signer_last_error','_cr_signer_last_internal_seconds','_cr_string_free','_cr_bytes_free','_cr_version','_malloc','_free']" \
  -sEXPORTED_RUNTIME_METHODS="['stringToUTF8','UTF8ToString','lengthBytesUTF8','HEAPU8']" \
  ...
```

The resulting `credentio.wasm` and `credentio.js` bundle all C2PA extractors, parsers, cryptographic validators, and memory management into an isomorphic ES module that executes across browser and server environments.

