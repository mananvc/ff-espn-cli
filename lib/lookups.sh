#!/usr/bin/env bash
# Lookup tables for ESPN's numeric codes.
# ESPN's API returns positions, lineup slots, and NFL teams as numbers
# (e.g. lineup slot 20 = Bench). None of these are documented, so each table
# was checked against real players in tests/fixtures/roster.json.

declare -A POSITION_NAMES=(
  [1]=QB [2]=RB [3]=WR [4]=TE [5]=K [16]=D/ST
)

declare -A SLOT_NAMES=(
  [0]=QB [2]=RB [4]=WR [6]=TE [16]=D/ST [17]=K
  [20]=Bench [21]=IR [23]=FLEX
)

declare -A PRO_TEAMS=(
  [0]=FA   [1]=ATL  [2]=BUF  [3]=CHI  [4]=CIN  [5]=CLE  [6]=DAL  [7]=DEN
  [8]=DET  [9]=GB   [10]=TEN [11]=IND [12]=KC  [13]=LV  [14]=LAR [15]=MIA
  [16]=MIN [17]=NE  [18]=NO  [19]=NYG [20]=NYJ [21]=PHI [22]=ARI [23]=PIT
  [24]=LAC [25]=SF  [26]=SEA [27]=TB  [28]=WSH [29]=CAR [30]=JAX [33]=BAL
  [34]=HOU
)

# An unknown ID prints as "?<id>" instead of crashing, so if ESPN adds a new
# code, it shows up visibly in the output and is easy to add to a table.
position_name()   { echo "${POSITION_NAMES[$1]:-?$1}"; }
slot_name()       { echo "${SLOT_NAMES[$1]:-?$1}"; }
pro_team_abbrev() { echo "${PRO_TEAMS[$1]:-?$1}"; }

# Bench (20) and IR (21) players don't count toward a team's weekly score.
is_starter() { [[ "$1" != 20 && "$1" != 21 ]]; }
