#!/usr/bin/env bash
# ff week N: your matchup for week N with points scored by every player on
# both teams.

cmd_week() {
  local week="${1:-}"
  if ! [[ "$week" =~ ^[0-9]+$ ]] || (( week < 1 || week > 18 )); then
    echo "ff: usage: ff week N (N is a week number from 1 to 18)" >&2
    exit 1
  fi

  local week_json team_id
  week_json=$(matchup_json "$week")
  team_id=$(my_team_id "$week_json")

  # Each matchup has a home and an away side; put your side first so the
  # output always reads "you vs. opponent".
  local sides
  sides=$(jq -c --argjson w "$week" --argjson id "$team_id" '
    first(.schedule[] | select(.matchupPeriodId == $w)
          | select(.home.teamId == $id or .away.teamId == $id))
    | if .home.teamId == $id then [.home, .away] else [.away, .home] end' <<<"$week_json")
  if [[ -z "$sides" ]]; then
    echo "ff: no matchup found for week $week" >&2
    exit 1
  fi

  local side
  for side in 0 1; do
    report_jq --argjson w "$week" --argjson side "$side" --argjson sides "$sides" '
      . as $league
      | $sides[$side] as $team
      | ($league.teams[] | select(.id == $team.teamId) | team_name) as $name
      | "Week \($w): \($name), \($team.totalPoints | pts) points",
        "Slot\tPlayer\tPos\tPoints",
        ($team.rosterForCurrentScoringPeriod.entries
         | sort_by(.lineupSlotId | slot_rank)[]
         | [(.lineupSlotId | slot_name), .playerPoolEntry.player.fullName,
            (.playerPoolEntry.player.defaultPositionId | pos_name),
            (.playerPoolEntry.appliedStatTotal // 0 | pts)]
         | @tsv)' <<<"$week_json" \
      | {
          # The first line is the table title; the rest are the table rows.
          IFS= read -r title
          print_table "$title"
        }
  done
}
