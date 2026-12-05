#!/usr/bin/env bash
# ff whatif ppr|half|standard|N: replays the season with a different number
# of points per reception and shows how every team's record would change.

# ESPN's stat ID for receptions, in both the league's scoring rules and each
# player's weekly stat line.
RECEPTIONS_STAT=53

cmd_whatif() {
  local new_value
  case "${1:-}" in
    ppr)      new_value=1 ;;
    half)     new_value=0.5 ;;
    standard) new_value=0 ;;
    *)
      if [[ "${1:-}" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
        new_value="$1"
      else
        echo "ff: usage: ff whatif ppr|half|standard|N (N = points per reception)" >&2
        exit 1
      fi
      ;;
  esac

  local league_json team_id current_value last_week
  league_json=$(espn_fetch "view=mSettings&view=mTeam")
  team_id=$(my_team_id "$league_json")
  current_value=$(jq --argjson stat "$RECEPTIONS_STAT" \
    '(first(.settings.scoringSettings.scoringItems[]? | select(.statId == $stat) | .points) // 0)
     + 0  # arithmetic normalizes "1.0" to "1" for display' \
    <<<"$league_json")
  if awk -v a="$current_value" -v b="$new_value" 'BEGIN { exit !(a == b) }'; then
    echo "Your league already gives $current_value points per reception."
    return
  fi
  last_week=$(last_completed_week)
  if (( last_week < 1 )); then
    echo "ff: no completed weeks yet"
    return
  fi

  # Rescoring only needs each starter's receptions: every other stat is worth
  # the same under both rules, so new score = actual score + receptions x
  # (new value - current value). Position-specific bonuses (e.g. extra points
  # per catch for tight ends) are not modeled.
  local week week_json games=""
  for (( week = 1; week <= last_week; week++ )); do
    week_json=$(matchup_json "$week")
    games+=$(jq -c --argjson w "$week" --argjson stat "$RECEPTIONS_STAT" \
      --argjson delta "$(awk -v a="$current_value" -v b="$new_value" 'BEGIN { print b - a }')" '
      def receptions:
        first(.playerPoolEntry.player.stats[]?
              | select(.statSourceId == 0 and .statSplitTypeId == 1 and .scoringPeriodId == $w)
              | .stats[$stat | tostring]) // 0;
      def rescored:
        .totalPoints + $delta * ([.rosterForCurrentScoringPeriod.entries[]
                                  | select(.lineupSlotId != 20 and .lineupSlotId != 21)
                                  | receptions] | add // 0);
      # One line per team per game, carrying the opponent score, so records
      # can be totaled per team afterward.
      .schedule[] | select(.matchupPeriodId == $w and .home != null and .away != null)
      | [.home, .away] as [$a, $b]
      | ({team: $a.teamId, actual: $a.totalPoints, new: ($a | rescored),
          opp_actual: $b.totalPoints, opp_new: ($b | rescored)},
         {team: $b.teamId, actual: $b.totalPoints, new: ($b | rescored),
          opp_actual: $a.totalPoints, opp_new: ($a | rescored)})
    ' <<<"$week_json")$'\n'
  done

  local teams
  teams=$(jq -c '[.teams[] | {key: (.id | tostring), value: .}] | from_entries' <<<"$league_json")
  report_jq -s --argjson teams "$teams" --argjson id "$team_id" '
    def record($mine; $theirs):
      {w: (map(select(.[$mine] > .[$theirs])) | length),
       l: (map(select(.[$mine] < .[$theirs])) | length),
       t: (map(select(.[$mine] == .[$theirs])) | length)};
    def wlt: "\(.w)-\(.l)-\(.t)";
    "Team\tRecord now\tRecord what-if\tChange\tPoints for now\tPoints for what-if",
    (group_by(.team)
     | map({team: .[0].team, now: record("actual"; "opp_actual"), whatif: record("new"; "opp_new"),
            pf_now: (map(.actual) | add), pf_new: (map(.new) | add)})
     | sort_by(-.whatif.w, -.pf_new)[]
     | (.whatif.w - .now.w) as $change
     | [($teams[.team | tostring] | team_name) + (if .team == $id then " (you)" else "" end),
        (.now | wlt), (.whatif | wlt),
        (if $change > 0 then "+\($change) W" elif $change < 0 then "\($change) W" else "same" end),
        (.pf_now | pts), (.pf_new | pts)]
     | @tsv)' <<<"$games" \
    | print_table "Season replayed at $new_value points per reception (your league uses $current_value), weeks 1-$last_week"
}
