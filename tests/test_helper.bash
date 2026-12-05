# Shared setup for tests/ff.bats. Every test gets its own config, cache, and
# export folder in a temp directory, and a fake curl that serves the saved
# fixtures, so the tests run offline and never touch your real .env.

REPO="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"

setup() {
  export FIXTURES="$REPO/tests/fixtures"
  export PATH="$REPO/tests/fake_bin:$PATH"
  export FF_CONFIG="$BATS_TEST_TMPDIR/test.env"
  export FF_CACHE_DIR="$BATS_TEST_TMPDIR/cache"
  export FF_EXPORT_DIR="$BATS_TEST_TMPDIR/exports"
  export REQUEST_LOG="$BATS_TEST_TMPDIR/requests.log"
  # The SWID matches team 1 in the fixtures, so team 1 is "your" team.
  cat > "$FF_CONFIG" <<'ENV'
LEAGUE_ID=1420405865
SEASON=2026
ESPN_S2=test
SWID={A86EFE3E-5BBB-4BF5-B1DD-319FBE01A8A9}
ENV
}

# Loads ff's library files so a test can call one function directly.
load_ff_libs() {
  # The library files read SCRIPT_DIR, which ff normally sets.
  # shellcheck disable=SC2034
  SCRIPT_DIR="$REPO"
  for lib_file in "$REPO"/lib/*.sh; do
    # shellcheck source=/dev/null
    source "$lib_file"
  done
}

request_count() {
  if [[ -f "$REQUEST_LOG" ]]; then wc -l < "$REQUEST_LOG" | tr -d ' '; else echo 0; fi
}
