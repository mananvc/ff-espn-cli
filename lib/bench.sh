#!/usr/bin/env bash
# ff bench: for every completed week, how many points your lineup scored
# versus the best lineup you could have started from the same roster.

# jq function: the highest score possible from a roster, given the league's
# lineup slot counts (e.g. {"0":1,"2":2,"23":1,...}).
#
# A greedy "best player into each slot" approach is wrong here: some players
# are eligible at two positions (e.g. a WR who also qualifies at RB), and
# putting them in the first slot that fits can block a better lineup.
# Instead this is dynamic programming over "how many of each slot are still
# open": each player is either left out or put in one open slot they are
# eligible for, keeping the best total for every combination of open slots.
# ESPN lineups are small (about 300 combinations), so this stays fast.
BEST_LINEUP_JQ='
  def best_lineup_points($counts):
    ($counts | to_entries
      | map({slot: (.key | tonumber), open: .value})
      | map(select(.open > 0 and (.slot | is_starter)))) as $slots
    | reduce .[] as $player ({($slots | map(.open) | tojson): 0};
        . as $before
        | reduce ($before | to_entries[]) as $state ($before;
            ($state.key | fromjson) as $open
            | reduce range($slots | length) as $i (.;
                if $open[$i] > 0 and any($player.eligible[]; . == $slots[$i].slot) then
                  ($open | .[$i] -= 1 | tojson) as $next
                  | .[$next] = ([.[$next], $state.value + $player.pts] | max)
                else . end)))
    | [.[]] | max;
'

cmd_bench() {
  local league_json team_id slot_counts last_week
  league_json=$(espn_fetch "view=mSettings&view=mTeam")
  team_id=$(my_team_id "$league_json")
  slot_counts=$(jq -c '.settings.rosterSettings.lineupSlotCounts' <<<"$league_json")
  last_week=$(last_completed_week)
  if (( last_week < 1 )); then
    echo "ff: no completed weeks yet"
    return
  fi

  local week week_json
  {
    printf 'Week\tScored\tBest possible\tLeft on bench\n'
    # ESPN only returns per-player points for one week per request.
    for (( week = 1; week <= last_week; week++ )); do
      week_json=$(matchup_json "$week")
      report_jq --argjson w "$week" --argjson id "$team_id" --argjson counts "$slot_counts" \
        "$BEST_LINEUP_JQ"'
        first(.schedule[] | select(.matchupPeriodId == $w) | .home, .away
              | select(.teamId == $id))
        | [.rosterForCurrentScoringPeriod.entries[]
           | select(.lineupSlotId != 21)
           | {id: .playerPoolEntry.id,
              slot: .lineupSlotId,
              pts: (.playerPoolEntry.appliedStatTotal // 0),
              eligible: .playerPoolEntry.player.eligibleSlots}]
        | ([.[] | select(.slot | is_starter) | .pts] | add // 0) as $scored
        | best_lineup_points($counts) as $best
        | [$w, $scored, $best, $best - $scored] | @tsv' <<<"$week_json"
    done
  } | add_bench_totals | print_table "Points left on the bench"
}

# Formats the numbers to two decimals and appends a season total row.
add_bench_totals() {
  awk -F'\t' -v OFS='\t' '
    NR == 1 { print; next }
    {
      scored += $2; best += $3; left += $4
      printf "%s\t%.2f\t%.2f\t%.2f\n", $1, $2, $3, $4
    }
    END { printf "Total\t%.2f\t%.2f\t%.2f\n", scored, best, left }'
}
