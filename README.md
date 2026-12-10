# Credentio Contributions

[![CI](https://github.com/ghchinoy/credentio-contributions/actions/workflows/ci.yml/badge.svg)](https://github.com/ghchinoy/credentio-contributions/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)

Idiomatic, high-performance **Python**, **Go**, **Swift**, and **WebAssembly/TypeScript** bindings for [Google Credentio](https://mediaprovenance.googlesource.com/credentio/), the C2PA Content Credentials validator and signer.

---

## Table of Contents

- [Overview](#overview)
- [Quick Start](#quick-start)
  - [Option A: Use Prebuilt Binaries (Recommended)](#option-a-use-prebuilt-binaries-recommended)
  - [Option B: Build Native Libraries from Source](#option-b-build-native-libraries-from-source)
- [Language Usage (Choose Your Binding)](#language-usage-choose-your-binding)
  - [Python (`credentio`)](#python-credentio)
  - [Go (`github.com/ghchinoy/credentio-contributions/go`)](#go-githubcomghchinoycredentio-contributionsgo)
  - [Swift (`CredentioKit`)](#swift-credentiokit)
  - [WebAssembly / TypeScript (`@ghchinoy/credentio-wasm`)](#webassembly--typescript-ghchinoycredentio-wasm)
- [Command-Line Interfaces (CLI)](#command-line-interfaces-cli)
- [Distribution Status](#distribution-status)
- [Documentation Portal](#documentation-portal)
- [Contributing](#contributing)
- [License & Disclaimer](#license--disclaimer)

---

## Overview

[Google Credentio](https://mediaprovenance.googlesource.com/credentio/) is an open-source C++20 library for verifying and signing [C2PA Content Credentials](https://c2pa.org/) locally in-process without network overhead.

This repository provides language bindings built on a unified C-ABI bridge (`libcredentio_c`, `CredentioC.xcframework`, and `credentio.wasm`), supporting JPEG, PNG, GIF, TIFF/DNG, WebP, AVIF, HEIC, MP4, MOV, MP3, FLAC, WAV, PDF, and OOXML Office documents (`.docx`, `.pptx`, `.xlsx`), C2PA 2.2/2.4/2.5 manifests, and post-quantum `ML-DSA-44/65/87` COSE signature verification across four ecosystems:

- **WebAssembly/TypeScript (`@ghchinoy/credentio-wasm`):** Isomorphic single-threaded WebAssembly package for browsers, web workers, Node.js, and edge runtimes.
- **Python (`credentio`):** `cffi`-based library with typed dataclasses, context managers, and zero runtime dependencies.
- **Go (`github.com/ghchinoy/credentio-contributions/go`):** `cgo`-based package with thread-safe validators, `encoding/json` models, and functional options.
- **Swift (`CredentioKit`):** Actor-isolated Swift 6 package supporting macOS 14+ and iOS 16+ (prebuilt binaries target macOS arm64; other targets build from source).

---

## Quick Start

### Option A: Use Prebuilt Binaries (Recommended)

Pre-compiled release binaries for **macOS (arm64)**, **Linux (x86_64)**, and **WebAssembly** are attached to [GitHub Releases (`v0.3.1`)](https://github.com/ghchinoy/credentio-contributions/releases/tag/v0.3.1). Pick your language and install directly without compiling C++:

| Language | Install / Fetch Command | Detailed Guide |
| :--- | :--- | :--- |
| **Python** | `pip install https://github.com/ghchinoy/credentio-contributions/releases/download/v0.3.1/credentio-0.3.1-cp311-cp311-macosx_11_0_arm64.whl` | [python/README.md](python/README.md) |
| **Go** | `go get github.com/ghchinoy/credentio-contributions/go@v0.3.1` then `make fetch-lib` | [go/README.md](go/README.md) |
| **Swift** | Add `.package(url: "https://github.com/ghchinoy/credentio-contributions.git", from: "0.3.1")` to `Package.swift` | [swift/README.md](swift/README.md) |
| **WebAssembly / TS** | `npm install https://github.com/ghchinoy/credentio-contributions/releases/download/v0.3.1/ghchinoy-credentio-wasm-0.3.1.tgz` | [wasm/README.md](wasm/README.md) |

### Option B: Build Native Libraries from Source

Compile from source if you are contributing to this repository or targeting Intel macOS (`x86_64`), Linux `aarch64`, or iOS devices.

**Prerequisites:**
- **Operating System:** macOS (Apple Silicon or Intel) or Linux (`x86_64`, `aarch64`)
- **C++ Toolchain:** Clang supporting C++20 and [Bazel 7.0+](https://bazel.build/) (or `bazelisk`)
- **Language Toolchains (as needed):** Python 3.10+, Go 1.22+, Xcode 16+ (Swift), Node.js 18+ (WASM/TS)

1. **Clone Repositories:**
   Because Credentio is developed at `HEAD`, clone upstream alongside `credentio-contributions` and check out the pinned commit (`0397e7f`):

   ```bash
   git clone https://mediaprovenance.googlesource.com/credentio
   git -C credentio checkout 0397e7fa16e442291f5f1068e2dfce7bf181e794

   git clone https://github.com/ghchinoy/credentio-contributions.git
   cd credentio-contributions
   ```

   > **Note:** Build scripts auto-discover Credentio in `../credentio`, `~/projects/credentio`, or `/workspace/credentio`. Override with `export CREDENTIO_DIR="/path/to/credentio"`.

2. **Compile the Native Target for Your Language:**

   ```bash
   # Dynamic shared library (for Python and Go):
   make build-lib

   # Static XCFramework (for Swift / Apple platforms):
   make build-swift

   # Single-threaded WebAssembly binary (for TypeScript / Browser / Node.js):
   make build-wasm
   ```

---

## Language Usage (Choose Your Binding)

### Python (`credentio`)

Install from a prebuilt wheel (see Option A) or install in editable mode after `make fetch-lib` / `make build-lib`:

```bash
make python-install
```

Validate and sign a media file:

```python
from credentio import Signer, Validator

with Validator(skip_trust_checks=True) as validator:
    report = validator.validate_file("photo.jpg")

    if report.has_credentials:
        print(f"Status:     {report.badge.value.upper()}")  # 'SIGNED', 'UNSIGNED', 'INVALID'
        print(f"Generator:  {report.active_manifest.claim_generator}")
        print(f"Signer:     {report.active_manifest.signature.issuer}")
        print(f"Core Time:  {report.core_seconds * 1000:.2f} ms")
    else:
        print("No C2PA Content Credentials found.")

with Signer(claim_signer_key_pem=key_pem, claim_signer_cert_pem=cert_pem) as signer:
    res = signer.sign_file("input.png", "signed.png")
    print(f"Signed {res.byte_size} bytes in {res.core_seconds * 1000:.2f} ms")
```

Run tests: `make python-test`. Full guide: [python/README.md](python/README.md).

---

### Go (`github.com/ghchinoy/credentio-contributions/go`)

```go
package main

import (
	"fmt"
	"log"

	"github.com/ghchinoy/credentio-contributions/go"
)

func main() {
	validator, err := credentio.NewValidator(credentio.WithSkipTrustChecks(true))
	if err != nil {
		log.Fatalf("Failed to initialize validator: %v", err)
	}
	defer validator.Close()

	report, err := validator.ValidateFile("photo.jpg", "")
	if err != nil {
		log.Fatalf("Validation error: %v", err)
	}

	if report.HasCredentials {
		fmt.Printf("Status:     %s\n", report.Badge())
		fmt.Printf("Generator:  %s\n", report.ActiveManifest.ClaimGenerator)
		fmt.Printf("Signer:     %s\n", report.ActiveManifest.Signature.Issuer)
		fmt.Printf("Core Time:  %.2f ms\n", report.CoreSeconds*1000)
	} else {
		fmt.Println("No Content Credentials found.")
	}
}
```

Generate a C2PA test PKI and sign an asset in Go:

```go
pki, _ := credentio.GenerateTestPKI("My Organization")
signer, _ := credentio.NewSigner(
	pki.ClaimSignerKeyPEM,
	pki.ClaimSignerCertPEM,
	credentio.WithTSACredentials(pki.TSAKeyPEM, pki.TSACertPEM),
)
defer signer.Close()

res, _ := signer.SignFile("input.png", "signed.png", &credentio.SignParams{
	DigitalSourceType: credentio.DigitalSourceTypeDigitalCapture,
})
```

Run tests: `make go-test` (`CGO_ENABLED=1`). Full guide: [go/README.md](go/README.md).

---

### Swift (`CredentioKit`)

Add `CredentioKit` to your `Package.swift`, then validate or sign asynchronously with actor isolation:

```swift
import CredentioKit
import Foundation

let engine = CredentioNativeEngine(skipTrustChecks: true)
let report = try await engine.read(url: URL(fileURLWithPath: "photo.jpg"))

if report.hasCredentials {
    print("Status:    \(report.badge.rawValue.uppercased())")
    print("Generator: \(report.activeManifest?.claimGenerator ?? "Unknown")")
    print("Signer:    \(report.activeManifest?.signature?.issuer ?? "Unknown")")
}

// Sign a media asset in-process:
let signer = try CredentioSigner(claimSignerKeyPEM: keyPEM, claimSignerCertPEM: certPEM)
let signRes = try await signer.sign(
    inputURL: URL(fileURLWithPath: "input.png"),
    outputURL: URL(fileURLWithPath: "signed.png")
)
```

Run tests: `make swift-test`. Full guide: [swift/README.md](swift/README.md).

---

### WebAssembly / TypeScript (`@ghchinoy/credentio-wasm`)

Validate a media blob or byte buffer in browsers, workers, or Node.js:

```typescript
import { CredentioValidator } from '@ghchinoy/credentio-wasm';

// Initialize the single-threaded WebAssembly engine
const validator = await CredentioValidator.create({ skipTrustChecks: true });

try {
  const report = await validator.validateBlob(fileBlob);

  if (report.hasCredentials) {
    console.log(`Status:    ${report.badge.toUpperCase()}`); // 'SIGNED', 'UNSIGNED', 'INVALID'
    console.log(`Generator: ${report.primaryClaimGenerator}`);
    console.log(`Signer:    ${report.primarySignerIssuer}`);
    console.log(`Core Time: ${((report.coreSeconds ?? 0) * 1000).toFixed(2)} ms`);
  } else {
    console.log('No C2PA Content Credentials found.');
  }
} finally {
  validator.close();
}
```

Run tests: `make wasm-test`. Full guide: [wasm/README.md](wasm/README.md).

---

## Command-Line Interfaces (CLI)

Each native binding provides a command-line validator and signer implementing standard exit codes (`0=Signed`, `1=Unsigned`, `2=Invalid`):

```bash
# Generate a local C2PA test PKI (Go CLI):
./bin/credentio keygen -out-dir ./test_pki

# Sign an asset:
credentio sign input.png -o signed.png --key ./test_pki/claim_signer_key.pem --cert ./test_pki/claim_signer_cert.pem
./bin/credentio sign input.png -o signed.png -key ./test_pki/claim_signer_key.pem -cert ./test_pki/claim_signer_cert.pem
cd swift && swift run credentio-cli sign ../input.png -o ../signed.png --key ../test_pki/claim_signer_key.pem --cert ../test_pki/claim_signer_cert.pem

# Validate an asset:
credentio validate photo.jpg [--json]
./bin/credentio validate photo.jpg [-json]
cd swift && swift run credentio-cli validate ../photo.jpg [--json]
```

For an interactive terminal UI and Homebrew-installable binary (`brew install ghchinoy/tap/credentialctl`), see [credentialctl](https://github.com/ghchinoy/credentialctl). See the [CLI Tutorial](https://ghchinoy.github.io/credentio-contributions/cli/) for full execution patterns.

---

## Distribution Status

Pre-compiled binary releases and source packages are distributed across multiple ecosystems:

- **WebAssembly/TypeScript (`@ghchinoy/credentio-wasm`):** Pre-compiled single-threaded WebAssembly package and binaries attached to GitHub Releases (`ghchinoy-credentio-wasm-0.3.1.tgz`, `credentio.wasm`, `credentio.js`). npm registry publication will follow upstream coordination.
- **Swift (`CredentioKit`):** Swift Package Manager remote binary package linking pre-compiled `CredentioC.xcframework` (macOS arm64 prebuilt today; iOS and universal binaries build from source).
- **Python (`credentio`):** Pre-compiled binary wheels attached to GitHub Releases (macOS arm64 and Linux x86_64, Python 3.9 through 3.14). PyPI registry publication is coming soon.
- **Go:** Standard Go module with automated prebuilt library download via `make fetch-lib` (macOS arm64 and Linux x86_64) or direct compilation from source.

---

## Documentation Portal

This project includes an interactive [Astro Starlight](https://starlight.astro.build/) documentation site (`make docs-serve`):

- [Live Web Validator](https://credentio-validator.web.app/): Standalone in-browser C2PA validator app powered by `@ghchinoy/credentio-wasm`.
- [Changelog](CHANGELOG.md): Release history from `v0.1.0` through `v0.3.1` (`make changelog` previews unreleased commits).
- [Developer Guide](docs/developers_guide.md): Comprehensive guide to the C-ABI bridge, XCFramework build, and architecture.
- [ADR-0001: Shared C-ABI Strategy](docs/adr/0001-shared-c-abi-bindings.md): Architectural decision record for multi-language FFI.
- [ADR-0002: WebAssembly / Emscripten Bindings](docs/adr/0002-webassembly-emscripten-bindings.md): Architectural decision record for browser and Node.js WebAssembly compilation.
- [ADR-0003: Core Media Type Assessor](docs/adr/0003-core-media-type-assessor.md): Delegating C-ABI container and OOXML byte sniffing to upstream `CreateCoreMediaTypeAssessor()`.
- [Maintenance & Drift Detection](https://ghchinoy.github.io/credentio-contributions/maintenance/): Authoritative baseline pinning (`.credentio-pin`), `make analyze-drift`, and automated CI tracking.

---

## Contributing

Contributions, bug reports, and optimizations are welcome!

Please review our [Contributing Guidelines](CONTRIBUTING.md) and [Code of Conduct](CODE_OF_CONDUCT.md) before submitting a pull request or opening an issue.

---

## License & Disclaimer

Credentio Contributions is licensed under the **Apache License, Version 2.0**. See [LICENSE](LICENSE) for more information.

### Disclaimer
*This project is an open-source community contribution and is not an officially supported Google product. This project is not eligible for the Google Open Source Software Vulnerability Rewards Program.*
