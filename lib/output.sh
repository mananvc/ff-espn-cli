#!/usr/bin/env bash
# Output for every report. Reports print tab-separated rows (header first)
# and pipe them here, so terminal and CSV formatting live in one place.

# Set to true by the --csv flag in ff.
CSV_EXPORT=false

# FF_EXPORT_DIR lets the tests write CSVs to a throwaway folder.
EXPORT_DIR="${FF_EXPORT_DIR:-$SCRIPT_DIR/exports}"

# Usage: rows | print_table "Title"
# Prints an aligned table, or with --csv saves the rows to exports/ instead.
print_table() {
  local title="$1"
  if [[ "$CSV_EXPORT" == true ]]; then
    save_csv "$title"
  else
    printf '\n%s\n' "$title"
    column -t -s $'\t'
  fi
}

# Saves tab-separated rows from stdin as <EXPORT_DIR>/<title>.csv.
save_csv() {
  # Turn the title into a safe file name: "Week 11: Team" -> "week-11-team".
  local slug
  slug=$(tr '[:upper:]' '[:lower:]' <<<"$1" | tr -cs 'a-z0-9' '-' | sed 's/^-*//; s/-*$//')
  local file="$EXPORT_DIR/$slug.csv"
  mkdir -p "$EXPORT_DIR"

  # Quote every field and double any quotes inside it, so names with commas
  # or quotes (e.g. D/ST team names) open correctly in Sheets and Excel.
  awk -F'\t' '{
    for (i = 1; i <= NF; i++) {
      gsub(/"/, "\"\"", $i)
      printf "%s\"%s\"", (i > 1 ? "," : ""), $i
    }
    printf "\n"
  }' > "$file"
  echo "Saved ${file#"$SCRIPT_DIR"/}"
}
