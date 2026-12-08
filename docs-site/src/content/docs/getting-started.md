---
title: Quick Start
description: Install prebuilt Credentio bindings or compile native libraries from source for Python, Go, Swift, and WebAssembly.
---

Choose either prebuilt GitHub Release binaries for immediate setup or compile native C++ libraries from Google Credentio source, then jump directly to your language below.

---

## Option A: Use Prebuilt Binaries (Recommended)

Pre-compiled release binaries for **macOS (arm64)**, **Linux (x86_64)**, and **WebAssembly** are published on [GitHub Releases (`v0.3.0`)](https://github.com/ghchinoy/credentio-contributions/releases/tag/v0.3.0):

| Language | Install / Fetch |
| :--- | :--- |
| **Python** | `pip install https://github.com/ghchinoy/credentio-contributions/releases/download/v0.3.0/credentio-0.3.0-cp311-cp311-macosx_11_0_arm64.whl` |
| **Go** | `go get github.com/ghchinoy/credentio-contributions/go@v0.3.0` then `make fetch-lib` |
| **Swift** | Add `.package(url: "https://github.com/ghchinoy/credentio-contributions.git", from: "0.3.0")` to `Package.swift` |
| **WebAssembly / TS** | `npm install https://github.com/ghchinoy/credentio-contributions/releases/download/v0.3.0/ghchinoy-credentio-wasm-0.3.0.tgz` |

---

## Option B: Build Native Libraries from Source

Build from source when contributing to this repository or targeting Intel macOS (`x86_64`), Linux `aarch64`, or iOS devices.

### Prerequisites
- **Operating System:** macOS (Apple Silicon or Intel) or Linux (`x86_64` or `aarch64`)
- **C++ Toolchain:** Clang with C++20 support and [Bazel 7.0+](https://bazel.build/) (or `bazelisk`)
- **Language Toolchains (as needed):** Python 3.10+, Go 1.22+, Xcode 16+ (Swift), Node.js 18+ (WASM/TS)

### 1. Clone Repositories

Because Credentio is developed at `HEAD`, clone upstream alongside `credentio-contributions` and check out the validated commit (`0397e7f`):

```bash
git clone https://mediaprovenance.googlesource.com/credentio
git -C credentio checkout 0397e7fa16e442291f5f1068e2dfce7bf181e794

git clone https://github.com/ghchinoy/credentio-contributions.git
cd credentio-contributions
```

### 2. Compile Your Target's Native Library

```bash
# Dynamic shared library (for Python and Go):
make build-lib

# Static XCFramework (for Swift / Apple platforms):
make build-swift

# Single-threaded WebAssembly binary (for TypeScript / Browser / Node.js):
make build-wasm
```

---

## Choose Your Language

### Python (`credentio`)

Install from a prebuilt wheel above or run `make python-install` in editable mode after `make fetch-lib` / `make build-lib`, then create `example.py`:

```python
from credentio import Validator

with Validator(skip_trust_checks=True) as validator:
    report = validator.validate_file("sample.jpg")

    if report.has_credentials:
        print(f"Overall Status:   {report.badge.value.upper()}")
        print(f"Claim Generator:  {report.active_manifest.claim_generator}")
        print(f"Signer Issuer:    {report.active_manifest.signature.issuer}")
        print(f"Core Engine Time: {report.core_seconds * 1000:.2f} ms")
    else:
        print("No C2PA Content Credentials found in this asset.")
```

Run the script:
```bash
python3 example.py
```

---

### Go (`github.com/ghchinoy/credentio-contributions/go`)

Ensure `libcredentio_c` is staged (via `make fetch-lib` or `make build-lib`), then create `main.go`:

```go
package main

import (
	"fmt"
	"log"

	"github.com/ghchinoy/credentio-contributions/go"
)

func main() {
	validator, err := credentio.NewValidator(
		credentio.WithSkipTrustChecks(true),
	)
	if err != nil {
		log.Fatalf("Failed to initialize Credentio validator: %v", err)
	}
	defer validator.Close()

	report, err := validator.ValidateFile("sample.mp4", "")
	if err != nil {
		log.Fatalf("Validation failed: %v", err)
	}

	if report.HasCredentials {
		fmt.Printf("Status:           %s\n", report.Badge())
		fmt.Printf("Claim Generator:  %s\n", report.ActiveManifest.ClaimGenerator)
		fmt.Printf("Signer Issuer:    %s\n", report.ActiveManifest.Signature.Issuer)
		fmt.Printf("Core Engine Time: %.2f ms\n", report.CoreSeconds*1000)
	} else {
		fmt.Println("No Content Credentials found.")
	}
}
```

Run the program:
```bash
CGO_ENABLED=1 go run main.go
```

---

### Swift (`CredentioKit`)

Add `CredentioKit` to your `Package.swift`, then validate asynchronously:

```swift
import CredentioKit
import Foundation

let engine = CredentioNativeEngine(skipTrustChecks: true)
let report = try await engine.read(url: URL(fileURLWithPath: "sample.jpg"))

if report.hasCredentials {
    print("Status:           \(report.badge.rawValue.uppercased())")
    print("Claim Generator:  \(report.activeManifest?.claimGenerator ?? "Unknown")")
    print("Signer Issuer:    \(report.activeManifest?.signature?.issuer ?? "Unknown")")
}
```

---

### WebAssembly & TypeScript (`@ghchinoy/credentio-wasm`)

Install `@ghchinoy/credentio-wasm` from the `v0.3.0` release tarball and run in browsers, workers, or Node.js:

```typescript
import { CredentioValidator } from '@ghchinoy/credentio-wasm';

// Automatic cleanup with TypeScript 'using' (or call validator.close() in finally)
using validator = await CredentioValidator.create({ skipTrustChecks: true });

const report = await validator.validateBytes(mediaBuffer);

if (report.hasCredentials) {
  console.log(`Status:    ${report.badge.toUpperCase()}`);
  console.log(`Generator: ${report.primaryClaimGenerator}`);
  console.log(`Signer:    ${report.primarySignerIssuer}`);
} else {
  console.log('No C2PA Content Credentials found.');
}
```
