#!/usr/bin/env bash
# Output for every report. Reports print tab-separated rows (header first)
# and pipe them here, so formatting lives in one place.

# Usage: rows | print_table "Title"
print_table() {
  printf '\n%s\n' "$1"
  column -t -s $'\t'
}
