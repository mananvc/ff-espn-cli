#!/usr/bin/env bash
# ff waivers: free agents and waiver-wire players who have been beating their
# weekly projections over the last few completed weeks.

# How many recent weeks to compare. One week is too noisy (one big game),
# while a whole season undersells players who only recently got a bigger role.
WAIVER_WEEKS=4

# ESPN's player search returns at most this many players, most-owned first.
# Owned percentage keeps the list to players with real roles instead of the
# hundreds of deep backups who score zero.
WAIVER_POOL_SIZE=50

cmd_waivers() {
  local last_week first_week
  last_week=$(last_completed_week)
  if (( last_week < 1 )); then
    echo "ff: no completed weeks yet"
    return
  fi
  first_week=$(( last_week - WAIVER_WEEKS + 1 ))
  if (( first_week < 1 )); then
    first_week=1
  fi

  local filter
  filter=$(jq -nc --argjson size "$WAIVER_POOL_SIZE" '{players: {
    filterStatus: {value: ["FREEAGENT", "WAIVERS"]},
    limit: $size,
    sortPercOwned: {sortPriority: 1, sortAsc: false}}}')

  # Each request returns actual and projected points for one week only, so
  # collect one compact line per player per week, then combine them.
  local week week_json weekly_rows=""
  for (( week = first_week; week <= last_week; week++ )); do
    week_json=$(espn_fetch "view=kona_player_info&scoringPeriodId=$week" "$filter")
    weekly_rows+=$(jq -c --argjson w "$week" --argjson season "$SEASON" '
      # statSourceId 0 = actual points, 1 = projected; statSplitTypeId 1 = one week.
      def week_points($source):
        first(.player.stats[]?
              | select(.seasonId == $season and .scoringPeriodId == $w
                       and .statSourceId == $source and .statSplitTypeId == 1)
              | .appliedTotal) // 0;
      .players[]
      | {id, status, name: .player.fullName, pos: .player.defaultPositionId,
         team: .player.proTeamId, actual: week_points(0), projected: week_points(1)}
    ' <<<"$week_json")$'\n'
  done

  local report
  report=$(report_jq -s '
    group_by(.id)
    # A projection of 0 means a bye week or an injury; skip those weeks so
    # they do not drag the averages down.
    | map({info: .[0], played: [.[] | select(.projected > 0)]})
    | map(select((.played | length) >= 2))
    | map(.info + {
        games: (.played | length),
        avg_actual: ([.played[].actual] | add / length),
        avg_projected: ([.played[].projected] | add / length),
        beat: ([.played[] | select(.actual > .projected)] | length)})
    | map(select(.avg_actual > .avg_projected))
    | sort_by(-(.avg_actual - .avg_projected))
    | .[]
    | [.name, (.pos | pos_name), (.team | team_abbrev),
       (if .status == "WAIVERS" then "Waivers" else "FA" end),
       (.avg_actual | pts), (.avg_projected | pts),
       "\(.beat)/\(.games)"]
    | @tsv' <<<"$weekly_rows")

  if [[ -z "$report" ]]; then
    echo "No free agents beat their projections in weeks $first_week-$last_week."
    return
  fi
  {
    printf 'Player\tPos\tNFL\tStatus\tAvg pts\tAvg proj\tBeat proj\n'
    printf '%s\n' "$report"
  } | print_table "Free agents beating projections, weeks $first_week-$last_week"
}
