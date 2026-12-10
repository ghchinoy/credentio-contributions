---
title: Agent Plugin & Skill (c2pa-inspector)
description: Audit single media assets, batches, and directories for C2PA Content Credentials and AI provenance using autonomous Agent Plugins.
---

An [Agent Plugins v1.0.0](https://github.com/agentplugins/agent-plugins-spec) specification package and [Agent Skill](https://agentskills.io/specification.md) providing autonomous C2PA Content Credentials inspection, verification, and batch auditing for AI agents and developers.

> **Disclaimer:** This project is an open-source community contribution and is not an officially supported Google product.

---

## Overview

The `c2pa-inspector` plugin (`v1.2.0`) lets autonomous coding agents (such as Jetski, Claude Code, Gemini, or Copilot) and command-line developers inspect media assets (images, videos, audio, and documents) for embedded C2PA provenance metadata. Built on [Google Credentio](https://mediaprovenance.googlesource.com/credentio/) via [`ghchinoy/credentio-contributions`](https://github.com/ghchinoy/credentio-contributions) and [`ghchinoy/credentialctl`](https://github.com/ghchinoy/credentialctl), it audits cryptographic assertions, claim generators, signing certificates, and AI generation or training flags.

### Key Capabilities

- **Single and Multi-Asset Auditing:** Inspect single files, explicit lists of paths, or entire directory trees recursively.
- **Tri-Tier Engine Cascade:** Prefers [`credentialctl`](https://github.com/ghchinoy/credentialctl) on `PATH`, falls back to native `libcredentio_c` loaded via Python stdlib `ctypes` (zero pip dependencies), and finishes with a format-scoped pure-Python heuristic scanner that reports `UNVERIFIED` instead of `SIGNED`.
- **Fail-Closed Verification Option:** Pass `--require-native` in CI or security gates to exit with code `3` whenever neither `credentialctl` nor `libcredentio_c` is available.
- **AI Provenance and Training Consent:** Detects generative AI attribution (`trainedAlgorithmicMedia`, `compositeWithTrainedAlgorithmicMedia`), generative model prompts, and training or mining restrictions (`c2pa.ai_generative_training`, `cawg.data_mining`) while excluding human `digitalCapture` from `--filter ai-only`.
- **Structured JSON for Agents:** Emits machine-readable JSON schemas (`ai_attributed`, `unverified_count`, `summary`, and `assets`) for LLM tool calling and automated evaluation pipelines.
- **Specification Conformance:** Conforms to the Agent Plugins v1.0.0 Specification and Agent Skills Specification.

---

## Directory Structure

The plugin lives under `plugins/c2pa-inspector/` following Agent Plugins v1.0.0 §4.1 package containment:

```text
plugins/c2pa-inspector/
├── plugin.json               # Agent Plugins v1.0.0 package manifest (v1.2.0)
├── LICENSE                   # Apache 2.0 license
├── README.md                 # Plugin overview and usage guide
└── skills/
    └── c2pa-inspect/         # Core inspection skill
        ├── SKILL.md          # Skill instructions for autonomous agents
        ├── scripts/
        │   ├── inspect_c2pa.py       # Tri-tier batch inspector and CLI
        │   ├── fetch_native_lib.sh   # Prebuilt libcredentio_c binary fetcher
        │   └── test_inspect_c2pa.py  # Zero-dependency stdlib unittest suite
        ├── references/
        │   ├── c2pa-spec-guide.md    # C2PA assertions, schemas, and taxonomies
        │   ├── badge-states.md       # Validation criteria and status semantics
        │   └── ai-provenance.md      # AI attribution and training-mining guide
        └── assets/
            ├── sample_crjson_v1.json # C2PA v1 sample manifest fixture
            ├── sample_crjson_v2.json # C2PA v2 sample manifest fixture
            └── sample_ai_manifest.json # AI provenance metadata fixture
```

---

## Agent Discovery and Installation

Autonomous agents discover the skill automatically inside the repository or through the [Agent Skills CLI](https://agentskills.io):

### 1. Repository Discovery
Inside `credentio-contributions` or `agent-skills`, the skill lives at:
`plugins/c2pa-inspector/skills/c2pa-inspect/SKILL.md`

### 2. Native Verification Setup
Install either `credentialctl` (recommended for validation, signing, and local PKI generation) or the prebuilt `libcredentio_c` shared library (`linux-amd64` and `darwin-arm64`):

```bash
# Option A: Install credentialctl via Homebrew
brew install ghchinoy/tap/credentialctl

# Option B: Fetch prebuilt libcredentio_c for stdlib ctypes (zero pip deps)
./plugins/c2pa-inspector/skills/c2pa-inspect/scripts/fetch_native_lib.sh
```

Set `CREDENTIO_LIB_SHA256` to enforce checksum verification, or set `CREDENTIO_LIB_PATH` to point to a locally compiled shared library.

---

## Command-Line Usage

Run `inspect_c2pa.py` directly from any shell or agent tool call.

### 1. Inspect a Single Asset

```bash
python3 plugins/c2pa-inspector/skills/c2pa-inspect/scripts/inspect_c2pa.py photo.jpg
# Refuse unverified heuristic fallback in CI or security checks:
python3 plugins/c2pa-inspector/skills/c2pa-inspect/scripts/inspect_c2pa.py --require-native photo.jpg
```

Output detail card:
```text
====================================================================
  C2PA Provenance Report: photo.jpg
====================================================================
Path:        /workspace/photo.jpg
Size:        1.4 MB (1472810 bytes)
Media Type:  image/jpeg
Engine:      Google Credentio (C-ABI 0.3.1-credentio-c) (credentio_native_c)
Status:      SIGNED
Credentials: Present
Manifest:    urn:uuid:active-manifest-001
Title:       Landscape Sunset
Generator:   Credentio C2PA Tool 1.4.2
Issuer:      Google Authenticity CA
Algorithm:   es256
Signed Time: 2026-08-30T12:00:00+00:00
Assertions:  3 attached
--------------------------------------------------------------------
  Validation Details:
  [INFO] claimSignature.validated: Signature is cryptographically valid
Elapsed:     3.12 ms
====================================================================
```

### 2. Multi-Asset Batch Table

```bash
python3 plugins/c2pa-inspector/skills/c2pa-inspect/scripts/inspect_c2pa.py \
  photo1.jpg graphic2.png video3.mp4
```

Output:
```text
======================================================================================================
STATUS       ASSET                      FORMAT         GENERATOR              AI ATTRIBUTION          
======================================================================================================
SIGNED       photo1.jpg                 image/jpeg     Credentio C2PA Tool .. Human Capture           
SIGNED       graphic2.png               image/png      Photoshop 26.1.0       Human Capture           
SIGNED       video3.mp4                 video/mp4      GenAI Studio 3.0       AI Generated            
======================================================================================================
Total Scanned: 3
  SIGNED:      3 (100.0%)
  UNVERIFIED:  0 (0.0%)
  UNSIGNED:    0 (0.0%)
  INVALID:     0 (0.0%)
  AI ATTR:     1 (33.3%)
======================================================================================================
```

### 3. Recursive Directory Scanning

Scan an entire media directory tree:

```bash
python3 plugins/c2pa-inspector/skills/c2pa-inspect/scripts/inspect_c2pa.py \
  --dir ./assets --recursive
```

### 4. Machine-Readable JSON for Agent Pipelines

Pass `--json` to produce structured output for automated decision-making:

```bash
python3 plugins/c2pa-inspector/skills/c2pa-inspect/scripts/inspect_c2pa.py \
  --dir ./assets --recursive --json
```

Output JSON structure:

```json
{
  "summary": {
    "total_scanned": 12,
    "reported_count": 12,
    "signed_count": 10,
    "unverified_count": 0,
    "unsigned_count": 2,
    "invalid_count": 0,
    "ai_attributed_count": 4
  },
  "assets": [
    {
      "asset_path": "/workspace/assets/image.jpg",
      "byte_size": 204850,
      "media_type": "image/jpeg",
      "engine_id": "credentio_native_c",
      "engine_name": "Google Credentio (C-ABI 0.3.1-credentio-c)",
      "has_credentials": true,
      "badge": "signed",
      "spec_version": "2.2",
      "elapsed_seconds": 0.0034,
      "ai_attributed": true,
      "active_manifest": {
        "label": "urn:c2pa:manifest",
        "title": "Generated Artwork",
        "claim_generator": "GenAI Studio 3.0",
        "format": "image/jpeg",
        "signature": {
          "issuer": "AI Content CA",
          "algorithm": "es256",
          "time": "2026-08-30T14:00:00+00:00",
          "cert_serial_number": "11223344"
        },
        "ai_provenance": {
          "digital_source_type": "https://cv.iptc.org/newscodes/digitalsourcetype/trainedAlgorithmicMedia",
          "generative_model": {
            "name": "Imagen",
            "version": "3.0"
          },
          "prompt": "A tranquil mountain lake at dawn"
        },
        "assertions_count": 4,
        "validation_statuses_count": 1
      }
    }
  ]
}
```

### 5. Status and AI Provenance Filtering

Filter results by badge state or AI attribution flags:

```bash
# Filter only assets with generative AI origin or training opt-outs (excludes digitalCapture)
python3 plugins/c2pa-inspector/skills/c2pa-inspect/scripts/inspect_c2pa.py \
  --dir ./media --recursive --filter ai-only

# Filter only unsigned assets requiring credentials before publication
python3 plugins/c2pa-inspector/skills/c2pa-inspect/scripts/inspect_c2pa.py \
  --dir ./media --recursive --filter unsigned

# Force a specific engine tier (auto, credentialctl, native, or fallback)
python3 plugins/c2pa-inspector/skills/c2pa-inspect/scripts/inspect_c2pa.py \
  --engine native --claim-signer-trust ./anchors/ca.pem photo.jpg
```

---

## Tri-Tier Engine Architecture

```text
+-----------------------------------------------------------------------+
|                   Target Media File(s) or Directory                   |
+-----------------------------------------------------------------------+
                                   |
        +--------------------------+--------------------------+
        |                          |                          |
 [Tier 1: credentialctl]   [Tier 2: libcredentio_c]   [Tier 3: Fallback]
 - credentialctl validate  - Python stdlib ctypes     - Pure Python only
   --raw (on PATH)         - Zero pip dependencies    - Format-scoped scan
 - Full C2PA 2.2/2.4/2.5   - Custom trust PEMs        - JPEG APP11, PNG
   & ML-DSA verification   - Auto-discovers wheels,     caBX/caPt/caPI,
 - Also unlocks keygen       plugin lib/, Homebrew      RIFF, ISOBMFF,
   and sign commands       - Surfaces CR_STATUS_*       OOXML ZIP entries
                           - Sub-5 ms validation      - Reports UNVERIFIED
        |                          |                          |
        +--------------------------+--------------------------+
                                   |
                      [ Unified Provenance Report ]
                                   |
                 +-----------------+-----------------+
                 |                                   |
        [ Human Table Output ]              [ Structured JSON ]
```

1. **Tier 1, `credentialctl` CLI (`credentialctl_cli`):**
   Runs automatically when `credentialctl` is on `PATH` (or set via `CREDENTIALCTL_PATH`). Calls `credentialctl validate --raw` (passing `--claim-signer-trust` and `--tsa-trust` directly on `credentialctl v0.3.1+`, and routing to Tier 2 automatically if an older `credentialctl` binary is installed) for complete cryptographic verification using `ghchinoy/credentio-contributions/go` and `libcredentio_c`.
2. **Tier 2, Native Credentio C-ABI via stdlib `ctypes` (`credentio_native_c`):**
   Loads `libcredentio_c.so` or `libcredentio_c.dylib` directly through Python's built-in `ctypes` with zero pip dependencies. Evaluates RSA, ECDSA, EdDSA, and post-quantum `ML-DSA-44/65/87` COSE signatures, X.509 certificate chains, RFC 3161 timestamps, custom PEM trust anchors, and `CreateCoreMediaTypeAssessor()` format detection (OOXML `.docx`/`.pptx`/`.xlsx`, PDF, TIFF/DNG, BMFF, RIFF/WAV, and ID3/FLAC) in 3 to 5 milliseconds per file.
3. **Tier 3, Pure-Python Container Heuristic Scanner (`credentio_fallback`):**
   Runs only when neither `credentialctl` nor `libcredentio_c` is available and `--require-native` is not set. Emits a warning to `stderr` and scans format-scoped container structures without validating signatures or byte hashes, reporting matches as **`UNVERIFIED`** rather than `SIGNED`.

---

## Exit Codes

The script uses deterministic automation exit codes:

| Code | State | Description |
|---|---|---|
| `0` | `SUCCESS` | All examined files with credentials are valid, or multi-file informational scan completed without invalid assets. |
| `1` | `UNSIGNED` / `UNVERIFIED` | Single-file scan returned `UNSIGNED` or `UNVERIFIED`, or non-`SIGNED` assets were present under `--filter signed`. |
| `2` | `INVALID` | One or more files contain corrupted, modified, or invalid credentials, or the native engine reported a validation or I/O error. |
| `3` | `ERROR` | Target file or directory not found, invalid argument syntax, or `--require-native` requested without a native engine. |
