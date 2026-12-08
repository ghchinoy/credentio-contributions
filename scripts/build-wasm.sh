#!/usr/bin/env bash
# Copyright 2026 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# build-wasm.sh: builds WebAssembly engine (credentio.wasm & credentio.js)
# from native/credentio_c.cc via Bazel + Emscripten toolchains.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

PIN_FILE="${REPO_DIR}/.credentio-pin"
DEFAULT_SHA="0397e7fa16e442291f5f1068e2dfce7bf181e794"
if [[ -f "${PIN_FILE}" ]]; then
  DEFAULT_SHA="$(tr -d '[:space:]' < "${PIN_FILE}")"
fi

CREDENTIO_GIT_URL="${CREDENTIO_GIT_URL:-https://mediaprovenance.googlesource.com/credentio}"
CREDENTIO_SHA="${CREDENTIO_SHA:-${DEFAULT_SHA}}"

CONTAINER_BUILD=0
for arg in "$@"; do
  case "${arg}" in
    --direct)
      CONTAINER_BUILD=0
      ;;
    --in-container|--container)
      CONTAINER_BUILD=1
      ;;
    -h|--help)
      echo "Usage: ./scripts/build-wasm.sh [options]"
      echo ""
      echo "Options:"
      echo "  --direct       Build directly on host via Bazel + @emsdk (default when bazel is installed)"
      echo "  --container    Build inside container runtime (Apple container / Docker / Podman)"
      echo "  -h, --help     Show this help message"
      echo ""
      echo "Environment variables:"
      echo "  CREDENTIO_GIT_URL   Git repository URL (default: https://mediaprovenance.googlesource.com/credentio)"
      echo "  CREDENTIO_SHA       Git commit SHA to checkout (default: from .credentio-pin)"
      exit 0
      ;;
    *)
      echo "Unknown option: ${arg}" >&2
      echo "Run './scripts/build-wasm.sh --help' for usage." >&2
      exit 1
      ;;
  esac
done

echo "=== Building Google Credentio WebAssembly Engine ==="

# Function to execute direct Bazel compilation
run_direct_build() {
  local output_dir="$1"
  local credentio_dir=""
  local temp_clone=""

  for candidate in \
    "${CREDENTIO_DIR:-}" \
    "${HOME}/projects/credentio" \
    "${REPO_DIR}/../credentio" \
    "/workspace/credentio"; do
    if [[ -n "${candidate}" && -d "${candidate}" && -f "${candidate}/MODULE.bazel" ]]; then
      credentio_dir="${candidate}"
      break
    fi
  done

  if [[ -z "${credentio_dir}" ]]; then
    temp_clone="$(mktemp -d /tmp/credentio-wasm-build.XXXXXX)"
    echo "==> [Direct] Cloning Google Credentio (${CREDENTIO_SHA:0:7})..."
    git clone "${CREDENTIO_GIT_URL}" "${temp_clone}/credentio"
    if ! git -C "${temp_clone}/credentio" cat-file -e "${CREDENTIO_SHA}^{commit}" 2>/dev/null; then
      git -C "${temp_clone}/credentio" fetch origin "${CREDENTIO_SHA}" || git -C "${temp_clone}/credentio" fetch origin
    fi
    git -C "${temp_clone}/credentio" checkout "${CREDENTIO_SHA}"
    credentio_dir="${temp_clone}/credentio"
  else
    echo "==> [Direct] Using local Google Credentio at ${credentio_dir}..."
    local current_sha
    current_sha="$(git -C "${credentio_dir}" rev-parse HEAD 2>/dev/null || echo "")"
    if [[ -n "${CREDENTIO_SHA}" && "${current_sha}" != "${CREDENTIO_SHA}" ]]; then
      echo "==> [Direct] Syncing local Credentio checkout at ${credentio_dir} to ${CREDENTIO_SHA:0:7}..."
      if ! git -C "${credentio_dir}" cat-file -e "${CREDENTIO_SHA}^{commit}" 2>/dev/null; then
        git -C "${credentio_dir}" fetch origin "${CREDENTIO_SHA}" || git -C "${credentio_dir}" fetch origin
      fi
      git -C "${credentio_dir}" checkout "${CREDENTIO_SHA}"
    fi
  fi

  local orig_module
  local unpacked_dir
  orig_module="$(mktemp /tmp/credentio-module-bazel.XXXXXX)"
  unpacked_dir="$(mktemp -d /tmp/credentio-wasm-unpacked.XXXXXX)"
  cp -f "${credentio_dir}/MODULE.bazel" "${orig_module}"

  (
    cd "${credentio_dir}"
    if ! grep -q 'name = "emsdk"' MODULE.bazel; then
      echo "==> [Direct] Configuring emsdk Bazel toolchain..."
      echo 'bazel_dep(name = "emsdk", version = "6.0.8")' >> MODULE.bazel
    fi

    mkdir -p bindings_c
    cp -f "${REPO_DIR}/native/credentio_c.h" bindings_c/
    cp -f "${REPO_DIR}/native/credentio_c.cc" bindings_c/

    cat << 'BAZEL_EOF' > bindings_c/BUILD
load("@rules_cc//cc:defs.bzl", "cc_binary", "cc_library")

package(default_visibility = ["//visibility:public"])

cc_library(
    name = "credentio_c",
    srcs = ["credentio_c.cc"],
    hdrs = ["credentio_c.h"],
    copts = ["-std=c++20"],
    deps = [
        "//claim:local_signer",
        "//crypto:crypto_read_handler",
        "//crypto:crypto_write_handler",
        "//crypto:hash",
        "//crypto:templated_crypto_write_handler",
        "//crypto/default:default_crypto_read_handler",
        "//crypto/default:hasher",
        "//crypto/default:pem",
        "//formats:core_media_type_assessor",
        "//formats/bmff:writer",
        "//formats/gif:writer",
        "//formats/id3:writer",
        "//formats/jpeg:writer",
        "//formats/pdf:writer",
        "//formats/png:writer",
        "//formats/riff:writer",
        "//formats/tiff:writer",
        "//formats/zip:writer",
        "//generator",
        "//generator:generator_factory",
        "//generator:generator_options",
        "//proto:generator_cc_proto",
        "//testing:local_key_crypto_write_handler",
        "//utils:crjson",
        "//utils:media_type",
        "//utils:media_type_assessor",
        "//validator:asset_validator_impl",
        "//validator:result",
        "//validator:validator_options",
        "@abseil-cpp//absl/status",
        "@abseil-cpp//absl/status:statusor",
        "@abseil-cpp//absl/strings",
        "@nlohmann_json//:json",
        "@riegeli//riegeli/bytes:cfile_reader",
        "@riegeli//riegeli/bytes:cfile_writer",
        "@riegeli//riegeli/bytes:reader",
        "@riegeli//riegeli/bytes:string_reader",
        "@riegeli//riegeli/bytes:string_writer",
        "@riegeli//riegeli/bytes:writer",
    ],
    alwayslink = True,
)

cc_binary(
    name = "credentio.js",
    deps = [":credentio_c"],
    linkopts = [
        "-std=c++20",
        "-O3",
        "-sUSE_PTHREADS=0",
        "-sWASM=1",
        "-sALLOW_MEMORY_GROWTH=1",
        "-sMODULARIZE=1",
        "-sEXPORT_ES6=1",
        "-sEXPORT_NAME=createCredentioModule",
        "-sINITIAL_MEMORY=33554432",
        "-sSTACK_SIZE=5242880",
        "-sFORCE_FILESYSTEM=1",
        "-sENVIRONMENT=web,webview,worker,node",
        "-sEXPORTED_FUNCTIONS=['_cr_validator_create','_cr_validator_free','_cr_validate_file','_cr_validate_bytes','_cr_last_error','_cr_last_internal_seconds','_cr_signer_create','_cr_signer_free','_cr_sign_file','_cr_sign_bytes','_cr_signer_last_error','_cr_signer_last_internal_seconds','_cr_string_free','_cr_bytes_free','_cr_version','_malloc','_free']",
        "-sEXPORTED_RUNTIME_METHODS=['ccall','cwrap','stringToUTF8','UTF8ToString','lengthBytesUTF8','getValue','setValue','FS','HEAPU8','HEAP8','HEAP32']",
    ],
)
BAZEL_EOF

    echo "==> [Direct] Compiling WebAssembly target via Bazel..."
    bazel build --platforms=@emsdk//:platform_wasm --cxxopt="-std=c++20" //bindings_c:credentio.js

    echo "==> [Direct] Extracting WebAssembly bundle..."
    tar -xf bazel-bin/bindings_c/credentio.js -C "${unpacked_dir}"

    cp -f "${unpacked_dir}/credentio.js" "${output_dir}/credentio.js"
    cp -f "${unpacked_dir}/credentio.wasm" "${output_dir}/credentio.wasm"
    chmod 644 "${output_dir}"/credentio.*
  ) || {
    cp -f "${orig_module}" "${credentio_dir}/MODULE.bazel"
    cp -f "${REPO_DIR}/native/BUILD" "${credentio_dir}/bindings_c/BUILD" 2>/dev/null || true
    rm -rf "${orig_module}" "${unpacked_dir}"
    if [[ -n "${temp_clone}" ]]; then rm -rf "${temp_clone}"; fi
    return 1
  }

  cp -f "${orig_module}" "${credentio_dir}/MODULE.bazel"
  cp -f "${REPO_DIR}/native/BUILD" "${credentio_dir}/bindings_c/BUILD" 2>/dev/null || true
  rm -rf "${orig_module}" "${unpacked_dir}"
  if [[ -n "${temp_clone}" ]]; then rm -rf "${temp_clone}"; fi
}

STAGE_HOST_DIR="$(mktemp -d /tmp/credentio-wasm-stage.XXXXXX)"
trap 'rm -rf "${STAGE_HOST_DIR}"' EXIT

# Use direct Bazel build when bazel is available on host and container build was not explicitly requested
if [[ "${CONTAINER_BUILD}" -eq 0 ]] && command -v bazel >/dev/null 2>&1; then
  echo "==> Detected Bazel toolchain in environment; using direct @emsdk build."
  run_direct_build "${STAGE_HOST_DIR}"
else
  # Containerized compilation detection
  CONTAINER_CLI=""
  if command -v container >/dev/null 2>&1; then
    CONTAINER_CLI="container"
  elif command -v docker >/dev/null 2>&1; then
    CONTAINER_CLI="docker"
  elif command -v podman >/dev/null 2>&1; then
    CONTAINER_CLI="podman"
  fi

  if [[ -z "${CONTAINER_CLI}" ]]; then
    echo "==========================================================================" >&2
    echo "ERROR: Neither Bazel+Emscripten nor a container runtime (Apple container / Docker / Podman) was found." >&2
    echo "To compile WebAssembly binaries, install Apple container or Docker/Podman." >&2
    echo "==========================================================================" >&2
    exit 1
  fi

  IMAGE_NAME="credentio-wasm-builder:latest"
  echo "==> Using container toolchain: ${CONTAINER_CLI} (Image: ${IMAGE_NAME})..."

  # Build container image if needed
  if ! "${CONTAINER_CLI}" image ls 2>/dev/null | grep -q "credentio-wasm-builder"; then
    echo "==> Building ${IMAGE_NAME}..."
    "${CONTAINER_CLI}" build -t "${IMAGE_NAME}" -f "${SCRIPT_DIR}/wasm/Containerfile" "${SCRIPT_DIR}/wasm"
  fi

  # Ensure persistent cache volume exists
  if ! "${CONTAINER_CLI}" volume ls 2>/dev/null | grep -q "credentio-bazel-cache"; then
    "${CONTAINER_CLI}" volume create credentio-bazel-cache >/dev/null 2>&1 || true
  fi

  # Optional container resource limits (defaults to host available capacity)
  CONTAINER_RESOURCE_ARGS=()
  if [[ -n "${WASM_BUILD_CPUS:-}" ]]; then
    CONTAINER_RESOURCE_ARGS+=(--cpus "${WASM_BUILD_CPUS}")
  fi
  if [[ -n "${WASM_BUILD_MEM:-}" ]]; then
    CONTAINER_RESOURCE_ARGS+=(-m "${WASM_BUILD_MEM}")
  fi

  echo "==> Executing WebAssembly Bazel build inside container..."
  "${CONTAINER_CLI}" run --rm \
    ${CONTAINER_RESOURCE_ARGS[@]+"${CONTAINER_RESOURCE_ARGS[@]}"} \
    -v credentio-bazel-cache:/root/.cache \
    -v "${REPO_DIR}/native:/workspace/native:ro" \
    -v "${STAGE_HOST_DIR}:/workspace/output:rw" \
    -e CREDENTIO_GIT_URL="${CREDENTIO_GIT_URL}" \
    -e CREDENTIO_SHA="${CREDENTIO_SHA}" \
    "${IMAGE_NAME}" \
    /bin/bash -c "
      set -euo pipefail
      cd /tmp
      echo '==> [Container] Cloning Google Credentio (${CREDENTIO_SHA:0:7})...'
      git clone ${CREDENTIO_GIT_URL} credentio
      cd credentio
      if ! git cat-file -e ${CREDENTIO_SHA}^{commit} 2>/dev/null; then
        git fetch origin ${CREDENTIO_SHA} || git fetch origin
      fi
      git checkout ${CREDENTIO_SHA}

      echo '==> [Container] Configuring emsdk Bazel toolchain...'
      echo 'bazel_dep(name = \"emsdk\", version = \"6.0.8\")' >> MODULE.bazel

      mkdir -p bindings_c
      cp /workspace/native/credentio_c.h bindings_c/
      cp /workspace/native/credentio_c.cc bindings_c/

      cat << 'BAZEL_EOF' > bindings_c/BUILD
load(\"@rules_cc//cc:defs.bzl\", \"cc_binary\", \"cc_library\")

package(default_visibility = [\"//visibility:public\"])

cc_library(
    name = \"credentio_c\",
    srcs = [\"credentio_c.cc\"],
    hdrs = [\"credentio_c.h\"],
    copts = [\"-std=c++20\"],
    deps = [
        \"//claim:local_signer\",
        \"//crypto:crypto_read_handler\",
        \"//crypto:crypto_write_handler\",
        \"//crypto:hash\",
        \"//crypto:templated_crypto_write_handler\",
        \"//crypto/default:default_crypto_read_handler\",
        \"//crypto/default:hasher\",
        \"//crypto/default:pem\",
        \"//formats:core_media_type_assessor\",
        \"//formats/bmff:writer\",
        \"//formats/gif:writer\",
        \"//formats/id3:writer\",
        \"//formats/jpeg:writer\",
        \"//formats/pdf:writer\",
        \"//formats/png:writer\",
        \"//formats/riff:writer\",
        \"//formats/tiff:writer\",
        \"//formats/zip:writer\",
        \"//generator\",
        \"//generator:generator_factory\",
        \"//generator:generator_options\",
        \"//proto:generator_cc_proto\",
        \"//testing:local_key_crypto_write_handler\",
        \"//utils:crjson\",
        \"//utils:media_type\",
        \"//utils:media_type_assessor\",
        \"//validator:asset_validator_impl\",
        \"//validator:result\",
        \"//validator:validator_options\",
        \"@abseil-cpp//absl/status\",
        \"@abseil-cpp//absl/status:statusor\",
        \"@abseil-cpp//absl/strings\",
        \"@nlohmann_json//:json\",
        \"@riegeli//riegeli/bytes:cfile_reader\",
        \"@riegeli//riegeli/bytes:cfile_writer\",
        \"@riegeli//riegeli/bytes:reader\",
        \"@riegeli//riegeli/bytes:string_reader\",
        \"@riegeli//riegeli/bytes:string_writer\",
        \"@riegeli//riegeli/bytes:writer\",
    ],
    alwayslink = True,
)

cc_binary(
    name = \"credentio.js\",
    deps = [\":credentio_c\"],
    linkopts = [
        \"-std=c++20\",
        \"-O3\",
        \"-sUSE_PTHREADS=0\",
        \"-sWASM=1\",
        \"-sALLOW_MEMORY_GROWTH=1\",
        \"-sMODULARIZE=1\",
        \"-sEXPORT_ES6=1\",
        \"-sEXPORT_NAME=createCredentioModule\",
        \"-sINITIAL_MEMORY=33554432\",
        \"-sSTACK_SIZE=5242880\",
        \"-sFORCE_FILESYSTEM=1\",
        \"-sENVIRONMENT=web,webview,worker,node\",
        \"-sEXPORTED_FUNCTIONS=['_cr_validator_create','_cr_validator_free','_cr_validate_file','_cr_validate_bytes','_cr_last_error','_cr_last_internal_seconds','_cr_signer_create','_cr_signer_free','_cr_sign_file','_cr_sign_bytes','_cr_signer_last_error','_cr_signer_last_internal_seconds','_cr_string_free','_cr_bytes_free','_cr_version','_malloc','_free']\",
        \"-sEXPORTED_RUNTIME_METHODS=['ccall','cwrap','stringToUTF8','UTF8ToString','lengthBytesUTF8','getValue','setValue','FS','HEAPU8','HEAP8','HEAP32']\",
    ],
)
BAZEL_EOF

      echo '==> [Container] Compiling WebAssembly target via Bazel...'
      bazel build --jobs=8 --disk_cache=/root/.cache/bazel_disk --repository_cache=/root/.cache/bazel_repo --platforms=@emsdk//:platform_wasm --cxxopt=\"-std=c++20\" //bindings_c:credentio.js

      echo '==> [Container] Extracting WebAssembly bundle...'
      mkdir -p /tmp/unpacked
      tar -xf bazel-bin/bindings_c/credentio.js -C /tmp/unpacked

      cp /tmp/unpacked/credentio.js /workspace/output/credentio.js
      cp /tmp/unpacked/credentio.wasm /workspace/output/credentio.wasm
      chmod 644 /workspace/output/credentio.*
    "
fi

# 2. Stage artifacts to target locations
WASM_DIST_DIR="${REPO_DIR}/wasm/dist"
WASM_LIB_DIR="${REPO_DIR}/wasm/lib"
DOCS_WASM_DIR="${REPO_DIR}/docs-site/public/wasm"

mkdir -p "${WASM_DIST_DIR}" "${WASM_LIB_DIR}" "${DOCS_WASM_DIR}"

rm -f "${WASM_DIST_DIR}/credentio.js" "${WASM_DIST_DIR}/credentio.wasm"
rm -f "${WASM_LIB_DIR}/credentio.js" "${WASM_LIB_DIR}/credentio.wasm"
rm -f "${DOCS_WASM_DIR}/credentio.js" "${DOCS_WASM_DIR}/credentio.wasm"

cp -f "${STAGE_HOST_DIR}/credentio.js" "${WASM_DIST_DIR}/credentio.js"
cp -f "${STAGE_HOST_DIR}/credentio.wasm" "${WASM_DIST_DIR}/credentio.wasm"

cp -f "${STAGE_HOST_DIR}/credentio.js" "${WASM_LIB_DIR}/credentio.js"
cp -f "${STAGE_HOST_DIR}/credentio.wasm" "${WASM_LIB_DIR}/credentio.wasm"

cp -f "${STAGE_HOST_DIR}/credentio.js" "${DOCS_WASM_DIR}/credentio.js"
cp -f "${STAGE_HOST_DIR}/credentio.wasm" "${DOCS_WASM_DIR}/credentio.wasm"

chmod 644 "${WASM_DIST_DIR}"/credentio.* "${WASM_LIB_DIR}"/credentio.* "${DOCS_WASM_DIR}"/credentio.*

echo "======================================================="
echo "SUCCESS: Staged WebAssembly engine into:"
echo "  - wasm/dist/credentio.{js,wasm}"
echo "  - wasm/lib/credentio.{js,wasm}"
echo "  - docs-site/public/wasm/credentio.{js,wasm}"
echo "======================================================="
