# Changelog

All notable changes to `credentio-contributions` are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

> *This project is an open-source community contribution and is not an officially supported Google product.*

## [Unreleased]

## [0.3.1] - 2026-12-10

### Added
- `CHANGELOG.md` and `make changelog` (`scripts/generate-changelog.sh`) for generating Keep a Changelog release sections from git history.
- **Python 3.13 & 3.14 Wheels and Release Checksums (#15):** Upgraded `.github/workflows/release.yml` to `pypa/cibuildwheel@v4.4.0` building `cp39` through `cp314` wheels on Linux and macOS, published `.sha256` sidecars for `libcredentio_c`, and emitted a consolidated `SHA256SUMS` file on every release.
- **Tri-Tier `c2pa-inspector` Agent Plugin (`v1.2.0`, #14):** Added `credentialctl` CLI Tier-1 support (including `--claim-signer-trust` and `--tsa-trust` forwarding on `credentialctl v0.3.1+`), zero-dependency Python stdlib `ctypes` Tier-2 `libcredentio_c` loading, `--engine` and `--require-native` flags, format-scoped `UNVERIFIED` fallback, and a 14-test stdlib `unittest` suite (`test_inspect_c2pa.py`).

### Changed
- Restructured `README.md` and `docs-site/src/content/docs/getting-started.md` to separate prebuilt installation from source compilation and present Python, Go, Swift, and WebAssembly as language options rather than sequential steps.
- Updated `docs/developers_guide.md`, `docs-site/src/content/docs/architecture.md`, and all four language READMEs (`python/README.md`, `go/README.md`, `swift/README.md`, `wasm/README.md`) to reflect `v0.3.0` signing APIs, `CreateCoreMediaTypeAssessor()`, OOXML, and post-quantum `ML-DSA` support.
- Hardened `scripts/fetch-prebuilt-lib.sh` and `plugins/c2pa-inspector/skills/c2pa-inspect/scripts/fetch_native_lib.sh` with explicit `linux-amd64` / `darwin-arm64` platform guards, removal of legacy bare-filename fallback, and automatic `.sha256` / `CREDENTIO_LIB_SHA256` verification.

### Fixed
- **Validation Error Propagation Across All Five Bindings (#13):** Fixed unreachable non-OK `CR_STATUS_*` error handling when native `cr_validate_file` / `cr_validate_bytes` returns `NULL` with `CR_STATUS_IO_ERROR`, `CR_STATUS_INTERNAL_ERROR`, `CR_STATUS_INVALID_ARGUMENT`, or `CR_STATUS_UNSUPPORTED_FORMAT` across Go, Python, Swift, WebAssembly, and `c2pa-inspector`, and mapped `absl::StatusCode` via `MapValidationStatusToCode()` in `native/credentio_c.cc`.
- Excluded human `digitalCapture` assets from `ai_attributed` and `--filter ai-only` in `c2pa-inspector`, deduplicated repeated `claim_generator_info` version tokens, and parsed nested `validationResults.activeManifest` blocks.
- Corrected the WebAssembly cleanup call in `README.md` from `validator.dispose()` to `validator.close()`.

## [0.3.0] - 2026-12-07

### Added
- **Upstream Credentio `0397e7f` Baseline:**
  - Post-quantum cryptography (PQC) COSE signature verification for `ML-DSA-44`, `ML-DSA-65`, and `ML-DSA-87`.
  - C2PA `2.5.0` experimental spec version support (`SpecVersion::kC2pa_2_5_experimental`) and `claim_generator_info.specVersion` in `crJSON`.
  - Even-length RIFF/WAV manifest store padding (`pad_riff_manifest_store_to_even_size`) for `c2pa-rs` interoperability.
  - BMFF original + update manifest store merging via `jumbf::MergeSuperBoxes`, streaming BMFF iteration, DNG tag inspection, indirect PDF entry resolution, and zero-copy Riegeli chunk hashing.
- **Native Media Type Assessment ([ADR-0003](docs/adr/0003-core-media-type-assessor.md)):** Delegated `SniffMediaType()` in `native/credentio_c.cc` to upstream `credentio::CreateCoreMediaTypeAssessor()`, enabling in-memory OOXML (`.docx`, `.pptx`, `.xlsx`), DNG, raw MP3 sync, and ID3v2-prefixed FLAC detection without filename hints.
- **Upstream Drift & Impact Analyzer (`make analyze-drift`):** Added `scripts/analyze-credentio-upstream.sh` to inspect both `refs/heads/main` and open Gerrit CLs under `refs/changes/*`, classify C-ABI impact, and output recommendation tiers (`NONE`, `SKIP_LOW`, `REBUILD_RECOMMENDED`, `ABI_REVIEW_REQUIRED`).
- **Maintainer Playbook:** Added `docs/upstream-sync-playbook.md` documenting CI pre-testing of staged Gerrit CLs and the `upstream-drift` issue lifecycle.
- **Expanded Test Coverage:** Added C2PA `2.5.0`, `claim_generator_info.specVersion`, and PQC `ML-DSA-65` parser tests across all four languages plus RIFF/WAV auto-sniff sign-and-validate round-trip tests in Python and Go.

### Changed
- Migrated GitHub Actions macOS runners from retired `macos-14` to `macos-15` and updated the Python CI matrix to `3.10–3.14` for Ubuntu 26.04.
- Refreshed the Astro Starlight documentation site with Google Material 3 (GM3) tokens and self-hosted Google Sans Flex/Code fonts.

### Fixed
- Fixed `scripts/build-wasm.sh` to check out `CREDENTIO_SHA` on local checkouts and updated all three native build scripts to fetch unmerged Gerrit CL SHAs directly.
- Fixed `.github/workflows/drift-check.yml` job-level `env:` expression context and `set -e` handling on `DRIFT_DETECTED` exit code `1`.

## [0.2.2] - 2026-10-29

### Changed
- Aligned all five lockstep `ParseCrJSON` parsers (`go`, `python`, `swift`, `wasm`, and `c2pa-inspector`) with upstream `crJSON` field locations (`specVersion`, `dc:title`, `isUpdateManifest`) and failure keyword classification.
- Improved OOXML/ZIP validation routing in `native/credentio_c.cc` so `application/zip` resolves via `ZipAssessor`.
- Upgraded Node.js dependencies across `wasm/` and `docs-site/` to resolve October 2026 CVEs.

## [0.2.1] - 2026-10-22

### Changed
- Bumped upstream Google Credentio pin to `ee4078b`.
- Wired `instantiateWasm` for Cloudflare Workers and added the edge deployment guide (`docs/cloudflare-worker-guide.md`).

### Fixed
- Fixed C2PA v2 signature issuer and algorithm extraction across language parsers.

## [0.2.0] - 2026-10-17

### Added
- **In-Process C2PA Signing:** Added `cr_signer_*` C-ABI APIs and idiomatic signing wrappers (`Signer`, `CredentioSigner`, `NewSigner`, `GenerateTestPKI`) plus CLI `sign` and `keygen` subcommands across C-ABI, Python, Go, Swift, and WebAssembly.

### Changed
- Upgraded Astro Starlight docs site to Astro 7 / Starlight v0.42.

## [0.1.9] - 2026-10-17

### Added
- Introduced the `c2pa-inspector` Agent Plugin (`plugins/c2pa-inspector/`) and `c2pa-inspect` skill with documentation.

### Changed
- Synced upstream Google Credentio baseline to `cdc4101`.

## [0.1.8] - 2026-08-30

### Added
- **WebAssembly & TypeScript SDK (`@ghchinoy/credentio-wasm`):** Single-threaded Emscripten WASM engine (`credentio.wasm` & `credentio.js`), isomorphic TypeScript wrapper, Vitest suite, CI/release packaging, and documentation ([ADR-0002](docs/adr/0002-webassembly-emscripten-bindings.md)).

### Fixed
- Adaptive container resource sizing for WASM builds and CGO test execution with prebuilt libraries.

## [0.1.5] - 2026-08-29

### Added
- Container magic-byte MIME sniffing across C-ABI, Python, Go, and Swift (`SupportedFormats`).

## [0.1.4] - 2026-08-29

### Fixed
- Resolved transitive static archive bundling for `CredentioC.xcframework` and added release pre-flight symbol and size verification.

## [0.1.3] - 2026-08-26

### Fixed
- Used a package-relative `binaryTarget` path in `swift/Package.swift` for downstream SwiftPM compatibility.

## [0.1.2] - 2026-08-25

### Added
- Google C2PA Toolkit v2 schema parser support and automated `go/vX.Y.Z` Go sub-module tagging on release.

## [0.1.1] - 2026-08-25

### Added
- Upstream Credentio drift detection (`make check-drift`, `.credentio-pin`, and scheduled `.github/workflows/drift-check.yml`).

## [0.1.0] - 2026-08-25

### Added
- Initial release of shared C-ABI (`native/credentio_c.{h,cc}`) and native Python (`cffi`), Go (`cgo`), and Swift (`CredentioKit`) bindings with prebuilt GitHub Release distribution ([ADR-0001](docs/adr/0001-shared-c-abi-bindings.md)).

[Unreleased]: https://github.com/ghchinoy/credentio-contributions/compare/v0.3.1...HEAD
[0.3.1]: https://github.com/ghchinoy/credentio-contributions/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/ghchinoy/credentio-contributions/compare/v0.2.2...v0.3.0
[0.2.2]: https://github.com/ghchinoy/credentio-contributions/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/ghchinoy/credentio-contributions/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/ghchinoy/credentio-contributions/compare/v0.1.9...v0.2.0
[0.1.9]: https://github.com/ghchinoy/credentio-contributions/compare/v0.1.8...v0.1.9
[0.1.8]: https://github.com/ghchinoy/credentio-contributions/compare/v0.1.5...v0.1.8
[0.1.5]: https://github.com/ghchinoy/credentio-contributions/compare/v0.1.4...v0.1.5
[0.1.4]: https://github.com/ghchinoy/credentio-contributions/compare/v0.1.3...v0.1.4
[0.1.3]: https://github.com/ghchinoy/credentio-contributions/compare/v0.1.2...v0.1.3
[0.1.2]: https://github.com/ghchinoy/credentio-contributions/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/ghchinoy/credentio-contributions/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/ghchinoy/credentio-contributions/releases/tag/v0.1.0
