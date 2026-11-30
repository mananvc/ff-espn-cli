#!/usr/bin/env bash
# Lookup tables for ESPN's numeric codes.
# ESPN's API returns positions, lineup slots, and NFL teams as numbers
# (e.g. lineup slot 20 = Bench). None of these are documented, so each table
# was checked against real players in tests/fixtures/roster.json.

# The tables are read through a nameref in table_to_json, which ShellCheck
# can't follow, so it would otherwise report them as unused.
# shellcheck disable=SC2034
declare -A POSITION_NAMES=(
  [1]=QB [2]=RB [3]=WR [4]=TE [5]=K [16]=D/ST
)

# shellcheck disable=SC2034
declare -A SLOT_NAMES=(
  [0]=QB [2]=RB [4]=WR [6]=TE [16]=D/ST [17]=K
  [20]=Bench [21]=IR [23]=FLEX
)

# shellcheck disable=SC2034
declare -A PRO_TEAMS=(
  [0]=FA   [1]=ATL  [2]=BUF  [3]=CHI  [4]=CIN  [5]=CLE  [6]=DAL  [7]=DEN
  [8]=DET  [9]=GB   [10]=TEN [11]=IND [12]=KC  [13]=LV  [14]=LAR [15]=MIA
  [16]=MIN [17]=NE  [18]=NO  [19]=NYG [20]=NYJ [21]=PHI [22]=ARI [23]=PIT
  [24]=LAC [25]=SF  [26]=SEA [27]=TB  [28]=WSH [29]=CAR [30]=JAX [33]=BAL
  [34]=HOU
)

# Converts one of the tables above to a JSON object, e.g. {"1":"QB",...}.
table_to_json() {
  local -n table="$1"
  local key
  for key in "${!table[@]}"; do
    printf '%s\t%s\n' "$key" "${table[$key]}"
  done | jq -Rn '[inputs | split("\t") | {(.[0]): .[1]}] | add'
}

# The reports translate IDs inside jq rather than calling a Bash function per
# player, so the tables are handed to jq as one JSON object. Bash stays the
# single place the tables are defined.
lookups_json() {
  jq -n \
    --argjson pos "$(table_to_json POSITION_NAMES)" \
    --argjson slot "$(table_to_json SLOT_NAMES)" \
    --argjson team "$(table_to_json PRO_TEAMS)" \
    '{pos: $pos, slot: $slot, team: $team}'
}
