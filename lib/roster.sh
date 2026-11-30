#!/usr/bin/env bash
# ff roster: your players with lineup slot, position, NFL team, and injury status.

cmd_roster() {
  local league_json team_id
  league_json=$(espn_fetch "view=mRoster&view=mTeam")
  team_id=$(my_team_id "$league_json")

  report_jq --argjson id "$team_id" '
    first(.teams[] | select(.id == $id))
    | "Slot\tPlayer\tPos\tNFL\tStatus",
      (.roster.entries | sort_by(.lineupSlotId | slot_rank)[]
       | .playerPoolEntry.player as $p
       | [(.lineupSlotId | slot_name), $p.fullName, ($p.defaultPositionId | pos_name),
          ($p.proTeamId | team_abbrev), ($p.injuryStatus // "ACTIVE")]
       | @tsv)' <<<"$league_json" \
    | print_table "Roster: $(team_name_for "$league_json" "$team_id")"
}
