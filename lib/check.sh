#!/usr/bin/env bash
# ff check: confirms .env is filled in and ESPN accepts the request.

cmd_check() {
  local league_json
  league_json=$(espn_fetch "view=mSettings&view=mTeam")
  jq -r '"Connected to \(.settings.name): \(.teams | length) teams, \(.seasonId) season"' <<<"$league_json"
}
