#!/usr/bin/env bash
# Writes a short Markdown report of what failed in a CI run: compiler errors and
# failing tests, at most about 150 lines, so failures can be read without
# downloading the full logs.
#
# Usage: failure-report.sh <log directory> <output file>
set -u

LOG_DIR="${1:?log directory}"
OUT="${2:?output file}"
MAX_LINES=150
MAX_BYTES=60000

RUN_URL="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-}/actions/runs/${GITHUB_RUN_ID:-}"
SHA="${GITHUB_SHA:-unknown}"

# Lines worth showing: errors, failed tests and failed assertions. Warnings are left out.
PATTERN='(error:|fatal error|\*\* (BUILD|TEST|ARCHIVE) FAILED|Testing failed|Test Case .* failed|Test .* failed|XCTAssert|failed \(|error: |✖|Fatal error|Executed .* with [1-9][0-9]* failures?)'

{
  echo "### Genko CI failed"
  echo
  echo "Commit \`${SHA:0:7}\` · [full logs](${RUN_URL})"
  echo
  found=0
  for step in setup:"Project setup" core-test:"GenkoCore tests (swift test)" build:"App build" test:"Unit tests" uitest:"UI tests"; do
    name="${step%%:*}"
    label="${step#*:}"
    log="$LOG_DIR/$name.log"
    [[ -s "$log" ]] || continue
    lines="$(grep -E "$PATTERN" "$log" | grep -v -E 'warning:' | awk '!seen[$0]++' | tail -n "$MAX_LINES")"
    if [[ -z "$lines" ]]; then
      # Nothing matched. Only show the tail for the step that failed, which is the last log written.
      continue
    fi
    found=1
    echo "#### $label"
    echo
    echo '```'
    echo "$lines"
    echo '```'
    echo
  done
  if [[ "$found" -eq 0 ]]; then
    last="$(ls -t "$LOG_DIR"/*.log 2>/dev/null | head -n 1)"
    if [[ -n "$last" ]]; then
      echo "No error lines were recognized. The last 60 lines of \`$(basename "$last")\`:"
      echo
      echo '```'
      tail -n 60 "$last"
      echo '```'
    else
      echo "No build or test log was captured. See the full logs."
    fi
  fi
} > "$OUT"

# Keep the report under GitHub's comment size limit.
if [[ "$(wc -c < "$OUT")" -gt "$MAX_BYTES" ]]; then
  head -c "$MAX_BYTES" "$OUT" > "$OUT.tmp"
  printf '\n```\n\n(Report cut short. See the full logs.)\n' >> "$OUT.tmp"
  mv "$OUT.tmp" "$OUT"
fi
