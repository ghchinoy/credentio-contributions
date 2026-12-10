# Maintainer Playbook: Upstream Credentio Sync and Pre-Testing

> *This project is an open-source community contribution and is not an officially supported Google product.*

This playbook documents the repeatable workflow for monitoring upstream [Google Credentio](https://mediaprovenance.googlesource.com/credentio/), pre-testing staged Gerrit release CLs, coordinating state via the `upstream-drift` GitHub issue, and publishing updated language bindings.

---

## 1. Check Active Tracking State First

Before starting an upstream analysis or build, check whether an open `upstream-drift` issue already tracks a pre-tested commit or post-merge checklist:

```bash
gh issue list --label upstream-drift --state open
make analyze-drift
```

- `make analyze-drift` (`./scripts/analyze-credentio-upstream.sh --include-pending`) inspects both `refs/heads/main` and open Gerrit CLs under `refs/changes/*`.
- It filters out Gerrit NoteDb `/meta` commits, superseded patchsets, merged or abandoned CLs, and non-`main` repository ACL updates.
- It classifies touched files against `native/credentio_c.cc` and `native/BUILD` to output a deterministic recommendation tier: `NONE`, `SKIP_LOW`, `REBUILD_RECOMMENDED`, or `ABI_REVIEW_REQUIRED`.

---

## 2. How Upstream Copybara Releases Land

Upstream Google Credentio exports internal changes through weekly Copybara Gerrit CLs (typically uploaded on Fridays under `refs/changes/<shard>/<cl>/<patchset>`):

1. **Multi-Patchset Staging:** A single Gerrit CL can accumulate multiple patchsets across consecutive weeks before merging to `refs/heads/main`.
2. **Pre-Test vs. Merge Delta:** Always record the exact 40-character commit SHA of any pre-tested patchset in the open `upstream-drift` issue.
3. **Fast-Path vs. Delta Re-Validation Upon Merge:**
   - **Exact Match (`merged_sha == pretested_sha`):** If CL merges at the exact SHA that already passed CI `verify-builds`, skip redundant local builds and proceed directly to updating `.credentio-pin` and cutting a release.
   - **Newer Patchset Merged (`merged_sha != pretested_sha`):** Inspect only the delta introduced after the pre-tested patchset:
     ```bash
     ./scripts/analyze-credentio-upstream.sh --base "<pretested_sha>" --target "<merged_sha>"
     ```
     Check Monday's automated `drift-check.yml` run (or trigger `workflow_dispatch`) to verify the final merged commit before bumping `.credentio-pin`.

---

## 3. Prefer Ephemeral CI Pre-Testing Over Local Builds

When pre-testing an unmerged Gerrit CL (`refs/changes/<shard>/<cl>/<ps>`), prefer dispatching the GitHub Actions workflow instead of compiling locally:

```bash
gh workflow run drift-check.yml -f target_ref="refs/changes/<shard>/<cl>/<ps>"
gh run list --workflow=drift-check.yml --limit 3
```

### Why Prefer CI Pre-Testing
- Runs on an isolated `macos-15` runner that compiles `libcredentio_c.dylib`, `CredentioC.xcframework`, and `credentio.{js,wasm}` from a single shared `CREDENTIO_DIR` and executes the Python, Go, Swift, and WebAssembly test suites.
- Leaves your local `../credentio` checkout and staged release binaries untouched.
- Does not open or spam GitHub issues when `refs/heads/main` is still `IN_SYNC`.

### Local Pre-Test Rollback Procedure
If you do run a local pre-test with `CREDENTIO_SHA=<unmerged_sha>`, `make test` does not rebuild native binaries automatically; you must run `make build-lib`, `make build-swift`, and `make build-wasm` explicitly before their test targets.

After local pre-testing completes, always restore `../credentio` and the current release binaries (`vX.Y.Z`, shown below for `v0.3.1`) so uncommitted experimental binaries do not leak into local packaging:

```bash
PINNED_SHA="$(tr -d '[:space:]' < .credentio-pin)"
git -C ../credentio checkout "${PINNED_SHA}"

make fetch-lib
gh release download v0.3.1 -p 'CredentioC.xcframework.zip' -p 'credentio.wasm' -p 'credentio.js' -D "${TMPDIR:-/tmp}" --clobber
rm -rf swift/CredentioC.xcframework && unzip -q "${TMPDIR:-/tmp}/CredentioC.xcframework.zip" -d swift/
cp -f "${TMPDIR:-/tmp}/credentio.wasm" "${TMPDIR:-/tmp}/credentio.js" wasm/lib/
cp -f "${TMPDIR:-/tmp}/credentio.wasm" "${TMPDIR:-/tmp}/credentio.js" wasm/dist/
cp -f "${TMPDIR:-/tmp}/credentio.wasm" "${TMPDIR:-/tmp}/credentio.js" docs-site/public/wasm/
make test
```

---

## 4. Unified `upstream-drift` GitHub Issue Lifecycle

Maintain at most **one open issue** labeled `upstream-drift` per upstream release cycle. This single issue serves as shared state across human maintainers, coding agents, and `.github/workflows/drift-check.yml`:

1. **Pre-Merge (Optional Staging Phase):**
   When `make analyze-drift` detects a substantial staged Gerrit CL and you pre-test it in CI, open (or update) an issue with the `upstream-drift` label recording:
   - Staged Gerrit ref, patchset number, and 40-character SHA.
   - Link to the passing `drift-check.yml` CI run.
   - Candidate C-ABI or parser enhancements to evaluate once the CL merges.
2. **Upon Merge (Automated CI Handoff):**
   When the CL merges to `refs/heads/main`, `.github/workflows/drift-check.yml` queries open issues with label `upstream-drift`. Instead of creating a duplicate issue, it appends a `### Drift Update` comment containing the merged `main` SHA, impact report, and 4-language build status directly onto the existing issue thread.
3. **Release & Downstream Rollout:**
   Execute the two-step release workflow in `AGENTS.md` §5.4, reference `Closes #<issue_number>` in the release commit, and update downstream consumers:
   - `../credentialctl`: bump `github.com/ghchinoy/credentio-contributions/go@vX.Y.Z` and `./scripts/fetch-credentio-lib.sh`.
   - `../credentio-validator-web`: run `./scripts/update-engine.sh --release vX.Y.Z && npm run deploy`.

---

## 5. Technical and CI Guardrails Learned

1. **Production Dependency in `testing/`:**
   `native/credentio_c.cc` directly includes `testing/local_key_crypto_write_handler.h` (`//testing:local_key_crypto_write_handler`) for local PEM key signing. Never dismiss upstream diffs under `testing/` as test-only without checking `local_key_crypto_write_handler.*`.
2. **GitHub Actions Expression & Runner Constraints:**
   - Validate workflow edits with `go run github.com/rhysd/actionlint/cmd/actionlint@latest` before pushing.
   - Never reference `${{ runner.* }}` in job-level `jobs.<id>.env:` blocks; GitHub Actions only exposes `runner` inside `steps`, and job-level usage fails workflow parsing immediately on push.
   - Use `macos-15` (`macos-14` is retired) and Python `3.10+` on `ubuntu-latest` (Ubuntu 26.04 removed Python `3.9` from `actions/setup-python`).
