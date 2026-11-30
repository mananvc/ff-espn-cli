#!/usr/bin/env bash
# Helpers shared by every report: finding your team and running jq with the
# lookup tables and formatting functions loaded.

# jq functions available to every report_jq program. $L is lookups_json.
JQ_HELPERS='
  def pos_name: $L.pos[tostring] // "?\(.)";
  def slot_name: $L.slot[tostring] // "?\(.)";
  def team_abbrev: $L.team[tostring] // "?\(.)";
  def team_name: .name // "\(.location) \(.nickname)";
  # Bench (20) and IR (21) players do not count toward the weekly score.
  def is_starter: . != 20 and . != 21;
  # ESPN slot IDs are not in lineup order (FLEX is 23, after Bench at 20),
  # so sort by an explicit display order instead of the raw ID.
  def slot_rank: {"0":0,"2":1,"4":2,"6":3,"23":4,"16":5,"17":6,"20":7,"21":8}[tostring] // 6.5;
  # Two decimal places, like ESPN shows (98.2 -> "98.20").
  def pts: ((. * 100 | round) / 100 | tostring) as $s
    | if ($s | test("\\.")) then ($s + "0") | .[0:(index(".") + 3)] else $s + ".00" end;
'

# Usage: report_jq [jq args...] PROGRAM <<<"$json"
# Same argument order as jq, with the helpers and lookup tables preloaded.
report_jq() {
  local program="${*: -1}"
  local -a jq_args=("${@:1:$#-1}")
  # Built once per run: lookups_json starts several jq processes.
  if [[ -z "${LOOKUPS:-}" ]]; then
    LOOKUPS=$(lookups_json)
  fi
  jq -r --argjson L "$LOOKUPS" "${jq_args[@]}" "$JQ_HELPERS $program"
}

# Usage: my_team_id "$league_json"   (the JSON must include view=mTeam)
# Your team is the one whose owners include the SWID cookie from .env.
my_team_id() {
  local team_id
  team_id=$(jq -r --arg swid "$SWID" \
    'first(.teams[] | select(.owners | index($swid)) | .id) // empty' <<<"$1")
  if [[ -z "$team_id" ]]; then
    echo "ff: couldn't find your team. Check that SWID in .env belongs to a member of this league" >&2
    exit 1
  fi
  echo "$team_id"
}

# Prints the last week whose games are finished (the current week minus one).
last_completed_week() {
  local status_json
  status_json=$(espn_fetch "view=mStatus")
  echo $(( $(jq '.status.currentMatchupPeriod' <<<"$status_json") - 1 ))
}

# Usage: team_name_for "$league_json" TEAM_ID
team_name_for() {
  report_jq --argjson id "$2" 'first(.teams[] | select(.id == $id)) | team_name' <<<"$1"
}

# Usage: matchup_json WEEK
# Prints the box-score JSON for a week. Assumes one scoring period per matchup,
# which holds for the regular season; two-week playoff matchups would need
# scoringPeriodId and matchupPeriodId handled separately.
matchup_json() {
  espn_fetch "view=mMatchupScore&view=mBoxscore&view=mTeam&scoringPeriodId=$1"
}
