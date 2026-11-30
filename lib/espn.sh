#!/usr/bin/env bash
# ESPN API access for ff.
# ESPN's fantasy API is undocumented and can change without notice, so every
# request goes through espn_fetch: if ESPN changes something, only this file
# needs fixing.

ESPN_BASE="https://lm-api-reads.fantasy.espn.com/apis/v3/games/ffl"

# Reads LEAGUE_ID, SEASON, ESPN_S2, and SWID from the given .env file.
load_config() {
  local env_file="$1"
  if [[ ! -f "$env_file" ]]; then
    echo "ff: missing $env_file (run: cp .env.example .env, then fill it in)" >&2
    exit 1
  fi
  # shellcheck source=/dev/null
  source "$env_file"
  if [[ -z "${LEAGUE_ID:-}" || -z "${SEASON:-}" ]]; then
    echo "ff: LEAGUE_ID and SEASON must be set in $env_file" >&2
    exit 1
  fi
}

# Usage: espn_fetch VIEW [VIEW...]
# Prints the league JSON for the requested views (e.g. mRoster, mMatchup).
espn_fetch() {
  local url="$ESPN_BASE/seasons/$SEASON/segments/0/leagues/$LEAGUE_ID?"
  local view
  for view in "$@"; do
    url+="view=$view&"
  done

  # Public leagues ignore the cookies, so sending empty ones is harmless and
  # keeps one code path for public and private leagues.
  local response
  response=$(curl -sS -w '\n%{http_code}' \
    -b "espn_s2=${ESPN_S2:-}; SWID=${SWID:-}" "$url") || {
    echo "ff: could not reach ESPN (check your internet connection)" >&2
    exit 1
  }

  # curl appends the HTTP status on its own last line; split it off the body.
  local status="${response##*$'\n'}"
  local body="${response%$'\n'*}"

  case "$status" in
    200) printf '%s\n' "$body" ;;
    401) echo "ff: ESPN rejected the request (401). Check ESPN_S2 and SWID in .env" >&2; exit 1 ;;
    404) echo "ff: league $LEAGUE_ID not found for season $SEASON (404). Check LEAGUE_ID in .env" >&2; exit 1 ;;
    *)   echo "ff: unexpected response from ESPN (HTTP $status)" >&2; exit 1 ;;
  esac
}
