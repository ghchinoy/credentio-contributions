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
# generate-changelog.sh: Summarizes conventional git commits since the latest v*
# tag (or a specified range) into a Keep a Changelog v1.1.0 Markdown section.

set -euo pipefail

SINCE_REF=""
UNTIL_REF="HEAD"
VERSION_LABEL="Unreleased"

usage() {
  cat <<'EOF'
Usage: ./scripts/generate-changelog.sh [options]

Options:
  --since <ref>      Start git ref or tag (default: latest v* tag)
  --until <ref>      End git ref or tag (default: HEAD)
  --version <label>  Section header version (default: Unreleased)
  -h, --help         Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --since)
      SINCE_REF="${2:-}"
      shift 2
      ;;
    --until)
      UNTIL_REF="${2:-}"
      shift 2
      ;;
    --version)
      VERSION_LABEL="${2:-}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "ERROR: Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ -z "${SINCE_REF}" ]]; then
  SINCE_REF="$(git tag --list 'v*' --sort=-v:refname | head -n 1)"
fi

if [[ -n "${SINCE_REF}" ]]; then
  RANGE="${SINCE_REF}..${UNTIL_REF}"
else
  RANGE="${UNTIL_REF}"
fi

ADDED=()
CHANGED=()
FIXED=()
DOCS=()
OTHER=()

while IFS=$'\t' read -r short_sha subject; do
  [[ -z "${short_sha}" ]] && continue
  # Strip conventional prefix for cleaner changelog bullets
  clean_subject="$(echo "${subject}" | sed -E 's/^[a-z]+(\([^)]+\))?!?:[[:space:]]*//')"
  bullet="- ${clean_subject} (\`${short_sha}\`)"
  case "${subject}" in
    feat!*|feat:*|feat\(*)
      ADDED+=("${bullet}")
      ;;
    fix!*|fix:*|fix\(*)
      FIXED+=("${bullet}")
      ;;
    docs:*|docs\(*)
      DOCS+=("${bullet}")
      ;;
    refactor:*|refactor\(*|perf:*|perf\(*|chore:*|chore\(*|ci:*|ci\(*|build:*|build\(*)
      CHANGED+=("${bullet}")
      ;;
    *)
      OTHER+=("${bullet}")
      ;;
  esac
done < <(git log --no-merges --format='%h%x09%s' "${RANGE}")

TODAY="$(date +%Y-%m-%d)"
if [[ "${VERSION_LABEL}" == "Unreleased" ]]; then
  echo "## [Unreleased]"
else
  echo "## [${VERSION_LABEL#v}] - ${TODAY}"
fi
echo ""

print_group() {
  local title="$1"
  shift
  if [[ "$#" -gt 0 ]]; then
    echo "### ${title}"
    for item in "$@"; do
      echo "${item}"
    done
    echo ""
  fi
}

TOTAL=$(( ${#ADDED[@]} + ${#CHANGED[@]} + ${#FIXED[@]} + ${#DOCS[@]} + ${#OTHER[@]} ))
if [[ "${TOTAL}" -eq 0 ]]; then
  echo "_No commits found in range \`${RANGE}\`._"
  exit 0
fi

print_group "Added" ${ADDED[@]+"${ADDED[@]}"}
print_group "Changed" ${CHANGED[@]+"${CHANGED[@]}"}
print_group "Fixed" ${FIXED[@]+"${FIXED[@]}"}
print_group "Documentation" ${DOCS[@]+"${DOCS[@]}"}
print_group "Other" ${OTHER[@]+"${OTHER[@]}"}

if [[ -n "${SINCE_REF}" ]]; then
  echo "<!-- Compare: https://github.com/ghchinoy/credentio-contributions/compare/${SINCE_REF}...${UNTIL_REF} -->"
fi
