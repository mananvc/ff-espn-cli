#!/usr/bin/env bash
# ff trends [PLAYER]: an ASCII chart of points across the season.
# Without a name it charts your team's weekly score against the league
# average; with a name it charts that player's points in the weeks he was on
# your roster.

# Width of the longest bar, in characters. Fits an 80-column terminal next to
# the Week and Points columns.
TREND_BAR_WIDTH=40

cmd_trends() {
  local player_query="${*:-}"
  local league_json team_id last_week
  league_json=$(espn_fetch "view=mTeam")
  team_id=$(my_team_id "$league_json")
  last_week=$(last_completed_week)
  if (( last_week < 1 )); then
    echo "ff: no completed weeks yet"
    return
  fi

  local week week_json rows=""
  for (( week = 1; week <= last_week; week++ )); do
    week_json=$(matchup_json "$week")
    if [[ -z "$player_query" ]]; then
      rows+=$(team_week_row "$week" "$team_id" <<<"$week_json")$'\n'
    else
      rows+=$(player_week_row "$week" "$team_id" "$player_query" <<<"$week_json")$'\n'
    fi
  done

  if [[ -z "$player_query" ]]; then
    { printf 'Week\tYou\tLeague avg\tChart (# = you, | = league avg)\n'
      draw_bars <<<"$rows"
    } | print_table "Weekly points: $(team_name_for "$league_json" "$team_id")"
  else
    # The player's full name, from whichever week matched first.
    local player_name
    player_name=$(awk -F'\t' '$3 != "" { print $3; exit }' <<<"$rows")
    if [[ -z "$player_name" ]]; then
      echo "ff: no player matching '$player_query' was on your roster in weeks 1-$last_week" >&2
      exit 1
    fi
    { printf 'Week\tPoints\tChart\n'
      draw_bars <<<"$rows" | cut -f1,2,4
    } | print_table "Weekly points: $player_name"
  fi
}

# Prints "week <tab> your points <tab> league average" for one week.
team_week_row() {
  jq -r --argjson w "$1" --argjson id "$2" '
    [.schedule[] | select(.matchupPeriodId == $w) | .home, .away | select(. != null)]
    | [$w,
       (first(.[] | select(.teamId == $id)) | .totalPoints),
       (map(.totalPoints) | add / length)]
    | @tsv'
}

# Prints "week <tab> points <tab> full name" for the first player on your
# roster whose name contains the query (any case), or "week <tab> - <tab>"
# if no one matched that week.
player_week_row() {
  jq -r --argjson w "$1" --argjson id "$2" --arg q "$3" '
    first(.schedule[] | select(.matchupPeriodId == $w) | .home, .away
          | select(. != null and .teamId == $id))
    | first(.rosterForCurrentScoringPeriod.entries[]
            | select(.playerPoolEntry.player.fullName | ascii_downcase
                     | contains($q | ascii_downcase)))
    // null
    | if . == null then [$w, "-", ""]
      else [$w, .playerPoolEntry.appliedStatTotal, .playerPoolEntry.player.fullName] end
    | @tsv'
}

# Reads "week <tab> points <tab> third column" rows and adds a bar chart
# column. Bars are scaled so the highest score fills TREND_BAR_WIDTH. In team
# mode the third column is the league average and is drawn as a "|" marker,
# so a week where you beat the average shows the marker inside your bar.
draw_bars() {
  awk -F'\t' -v OFS='\t' -v width="$TREND_BAR_WIDTH" '
    NF { week[NR] = $1; pts[NR] = $2; third[NR] = $3; n = NR
         if ($2 != "-" && $2 > max) max = $2
         if ($3 ~ /^-?[0-9.]+$/ && $3 > max) max = $3 }
    END {
      for (i = 1; i <= n; i++) {
        if (pts[i] == "-") { print week[i], "-", third[i], ""; continue }
        # Negative scores (a bad D/ST week) get an empty bar.
        len = (max > 0 && pts[i] > 0) ? int(pts[i] / max * width + 0.5) : 0
        mark = (third[i] ~ /^-?[0-9.]+$/) ? int(third[i] / max * width + 0.5) : 0
        bar = ""
        for (j = 1; j <= (len > mark ? len : mark); j++)
          bar = bar (j == mark ? "|" : (j <= len ? "#" : " "))
        third_out = (third[i] ~ /^-?[0-9.]+$/) ? sprintf("%.2f", third[i]) : third[i]
        printf "%s\t%.2f\t%s\t%s\n", week[i], pts[i], third_out, bar
      }
    }'
}
