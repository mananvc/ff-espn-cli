#!/usr/bin/env bats
# Tests for ff. Run with: bats tests
# They use the fake curl in tests/fake_bin and the saved responses in
# tests/fixtures, so they run offline. tests/fixtures/mini is a two-team,
# two-week league small enough to work out every expected number by hand.

load test_helper

# --- Command line and config --------------------------------------------

@test "--help and no arguments both print usage" {
  run "$REPO/ff" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: ff <command>"* ]]
  run "$REPO/ff"
  [[ "$output" == *"Usage: ff <command>"* ]]
}

@test "unknown command fails with a hint" {
  run "$REPO/ff" banana
  [ "$status" -eq 1 ]
  [[ "$output" == *"unknown command 'banana'"* ]]
}

@test "missing config file explains how to create it" {
  FF_CONFIG="$BATS_TEST_TMPDIR/nope.env" run "$REPO/ff" check
  [ "$status" -eq 1 ]
  [[ "$output" == *"cp .env.example .env"* ]]
}

@test "config without a league ID is rejected" {
  printf 'SEASON=2026\n' > "$FF_CONFIG"
  run "$REPO/ff" check
  [ "$status" -eq 1 ]
  [[ "$output" == *"LEAGUE_ID and SEASON must be set"* ]]
}

@test "missing jq is reported before anything runs" {
  # A PATH holding only curl, so jq cannot be found. Running ff through
  # $BASH skips the shebang, which would also need bash on the PATH.
  PATH="$REPO/tests/fake_bin" run "$BASH" "$REPO/ff" check
  [ "$status" -eq 1 ]
  [[ "$output" == *"'jq' is not installed"* ]]
}

@test "week and whatif reject bad arguments" {
  run "$REPO/ff" week abc
  [[ "$output" == *"usage: ff week N"* ]]
  run "$REPO/ff" week 99
  [[ "$output" == *"usage: ff week N"* ]]
  run "$REPO/ff" whatif banana
  [ "$status" -eq 1 ]
  [[ "$output" == *"usage: ff whatif"* ]]
}

# --- Talking to ESPN ------------------------------------------------------

@test "check connects and names the league" {
  run "$REPO/ff" check
  [ "$status" -eq 0 ]
  [ "$output" = "Connected to Test League: 2 teams, 2026 season" ]
}

@test "401 and 404 from ESPN become readable errors" {
  FAKE_STATUS=401 run "$REPO/ff" check
  [ "$status" -eq 1 ]
  [[ "$output" == *"Check ESPN_S2 and SWID"* ]]
  FAKE_STATUS=404 run "$REPO/ff" check
  [[ "$output" == *"Check LEAGUE_ID"* ]]
}

@test "a second run is served from the cache and --fresh refetches" {
  run "$REPO/ff" bench
  local first
  first=$(request_count)
  [ "$first" -gt 0 ]
  run "$REPO/ff" bench
  [ "$(request_count)" -eq "$first" ]
  run "$REPO/ff" bench --fresh
  [ "$(request_count)" -gt "$first" ]
}

# --- Lookups and formatting -------------------------------------------------

@test "unknown ESPN IDs show as ?<id> instead of failing" {
  load_ff_libs
  run report_jq '[99 | team_abbrev, pos_name, slot_name] | join(" ")' <<<'null'
  [ "$output" = "?99 ?99 ?99" ]
}

@test "points always show two decimals" {
  load_ff_libs
  run report_jq '[98.2, 5, -2, 83.456] | map(pts) | join(" ")' <<<'null'
  [ "$output" = "98.20 5.00 -2.00 83.46" ]
}

@test "CSV export quotes fields and doubles inner quotes" {
  load_ff_libs
  printf 'Team\tNote\nSmith, Jones\tsaid "hi"\n' | save_csv "Quote Test"
  run cat "$FF_EXPORT_DIR/quote-test.csv"
  [ "${lines[0]}" = '"Team","Note"' ]
  [ "${lines[1]}" = '"Smith, Jones","said ""hi"""' ]
}

# --- Reports ----------------------------------------------------------------

@test "roster lists starters in lineup order with FLEX before the bench" {
  run "$REPO/ff" roster
  [ "$status" -eq 0 ]
  [[ "${lines[1]}" == "Slot"* ]]
  [[ "${lines[2]}" == "QB "* ]]
  local flex_line bench_line
  flex_line=$(grep -n '^FLEX' <<<"$output" | head -1 | cut -d: -f1)
  bench_line=$(grep -n '^Bench' <<<"$output" | head -1 | cut -d: -f1)
  [ "$flex_line" -lt "$bench_line" ]
}

@test "bench finds the best lineup when a player fits two slots" {
  # Week 1: greedy would start Flex Guy at RB and score 25; the best lineup
  # moves him to WR and starts Run Back at RB for 35.
  run "$REPO/ff" bench
  [ "$status" -eq 0 ]
  [[ "$output" == *"1      25.00   35.00          10.00"* ]]
  [[ "$output" == *"2      19.00   19.00          0.00"* ]]
  [[ "$output" == *"Total  44.00   54.00          10.00"* ]]
}

@test "waivers lists free agents beating projections and skips busts" {
  run "$REPO/ff" waivers
  [ "$status" -eq 0 ]
  [[ "$output" == *"Breakout WR"*"12.00"*"5.00"*"2/2"* ]]
  [[ "$output" != *"Bust RB"* ]]
}

@test "whatif ppr flips week 2 and costs My Team a win" {
  run "$REPO/ff" whatif ppr
  [ "$status" -eq 0 ]
  [[ "$output" == *"My Team (you)"*"2-0-0"*"1-1-0"*"-1 W"* ]]
  [[ "$output" == *"Rival"*"0-2-0"*"1-1-0"*"+1 W"* ]]
}

@test "whatif says so when the league already uses that rule" {
  run "$REPO/ff" whatif standard
  [ "$output" = "Your league already gives 0 points per reception." ]
}

@test "trends charts every week and rejects unknown players" {
  run "$REPO/ff" trends
  [ "$status" -eq 0 ]
  [[ "$output" == *"Weekly points: My Team"* ]]
  [[ "$output" == *"#"* ]]
  run "$REPO/ff" trends nobody
  [ "$status" -eq 1 ]
  [[ "$output" == *"no player matching 'nobody'"* ]]
}

@test "standings marks your team" {
  run "$REPO/ff" standings
  [[ "$output" == *"My Team (you)"* ]]
}
