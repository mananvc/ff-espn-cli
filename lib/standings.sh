#!/usr/bin/env bash
# ff standings: league table with record and points for/against.

cmd_standings() {
  local league_json team_id
  league_json=$(espn_fetch "view=mTeam&view=mStandings")
  team_id=$(my_team_id "$league_json")

  # ESPN's playoffSeed already applies the league's tiebreakers, so sort by it
  # instead of re-deriving the order from wins and points. Before standings
  # exist every seed is 0, so fall back to wins, then points scored.
  report_jq --argjson id "$team_id" '
    "Rank\tTeam\tW-L-T\tPoints for\tPoints against",
    (.teams
     | sort_by(if .playoffSeed > 0 then .playoffSeed else 99 end,
               -.record.overall.wins, -.record.overall.pointsFor)
     | to_entries[]
     | .key as $i | .value
     | .record.overall as $r
     | [$i + 1,
        (team_name + (if .id == $id then " (you)" else "" end)),
        "\($r.wins)-\($r.losses)-\($r.ties)",
        ($r.pointsFor | pts), ($r.pointsAgainst | pts)]
     | @tsv)' <<<"$league_json" \
    | print_table "Standings"
}
