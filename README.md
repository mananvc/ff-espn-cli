# ff: ESPN Fantasy Football CLI

A Bash command-line tool that pulls your ESPN fantasy football league data and turns it into reports for better lineup and waiver decisions.

## The Problem

ESPN Fantasy Football displays basic league stats but gives users no way to export that data and draw their own conclusions. Without it, managers can't easily tell how many points they left on their bench or which waiver-wire players consistently outperform their projections. ESPN's internal API does provide this data, but it is undocumented, requires login cookies for private leagues, and returns deeply nested JSON full of numeric codes instead of names.

`ff` fetches league data from ESPN's API, translates it into readable tables, and calculates reports ESPN doesn't offer, with an option to export everything to CSV.

## How It Works

![System Diagram](System_Diagram.png)

1. `ff` checks that `curl` and `jq` are installed, reads the command, and pulls out the `--csv` and `--fresh` flags.
2. It loads your league ID, season, and ESPN cookies from `.env`.
3. The command's function (`cmd_roster`, `cmd_bench`, ...) requests the data it needs through `espn_fetch`, the only function that talks to ESPN. Responses are cached in `.cache/` for 15 minutes, so reports that fetch every week of the season (`bench`, `trends`, `whatif`) are instant on a second run. A 401 or 404 becomes a readable error message.
4. Your team is found by matching your `SWID` cookie against each team's owners.
5. jq extracts and calculates the report, translating ESPN's numeric position, lineup slot, and NFL team codes with the lookup tables in `lib/lookups.sh`.
6. The rows are printed as an aligned table, or saved to `exports/` with `--csv`.

Each command lives in its own file in `lib/` as a function named `cmd_<name>`, so `ff` loads every file in `lib/` and adding a command means adding a file.

| File | Purpose |
|---|---|
| `ff` | Entry point: flag parsing, help text, and command dispatch |
| `lib/espn.sh` | Loads `.env`, makes every request to ESPN, and caches the responses |
| `lib/lookups.sh` | Tables translating ESPN's numeric IDs into names |
| `lib/league.sh` | Shared helpers: finding your team, jq formatting functions |
| `lib/output.sh` | Terminal table and CSV output |
| `lib/check.sh`, `roster.sh`, `week.sh`, `bench.sh`, `waivers.sh`, `standings.sh`, `trends.sh`, `whatif.sh` | One file per command |
| `tests/ff.bats` | Automated tests, using `tests/fake_bin/curl` and the saved responses in `tests/fixtures/` |

## Tech Stack

- **Language:** Bash 5 (macOS ships Bash 3.2, which lacks the associative arrays and namerefs used for the lookup tables)
- **Commands and utilities:** `curl` (HTTP requests), `jq` (JSON parsing and report calculations), `awk` (totals and CSV quoting), `column` (table alignment), `tr` and `sed` (export file names)
- **Development tools:** bats-core (tests), ShellCheck (configured in `.shellcheckrc`), Git and GitHub, Homebrew
- **Data storage:** league ID, season, and cookies in a git-ignored `.env` file; ESPN responses cached for 15 minutes in a git-ignored `.cache/` folder; reports exported as CSV to `exports/`; saved ESPN responses in `tests/fixtures/` for offline testing. No database.
- **Data source:** ESPN Fantasy Football's undocumented read API (`lm-api-reads.fantasy.espn.com`), using `view` parameters such as `mRoster`, `mBoxscore`, and `kona_player_info`. Private leagues are authenticated with the `espn_s2` and `SWID` cookies from a logged-in browser session.

## Setup

These steps are for macOS with [Homebrew](https://brew.sh) installed.

1. Install the dependencies:
   ```
   brew install bash jq
   ```
2. Clone the repo:
   ```
   git clone https://github.com/mananvc/ff-espn-cli.git
   cd ff-espn-cli
   ```
3. Create your config file:
   ```
   cp .env.example .env
   open -e .env
   ```
4. Fill in `.env`:
   - `LEAGUE_ID`: the number after `leagueId=` in your league's ESPN URL
   - `SEASON`: the season year, e.g. `2026`
   - `ESPN_S2` and `SWID` (private leagues only): in Chrome on espn.com, open DevTools (Cmd+Option+I), go to **Application → Cookies → https://fantasy.espn.com**, and copy each value. Keep the curly braces on `SWID`.

   Never commit `.env`. The cookies give access to your ESPN account.
5. Test the connection:
   ```
   ./ff check
   ```

If you see `ff: requires Bash 5`, your terminal is finding macOS's old Bash first. Run `brew install bash` and open a new terminal window.

### Running the tests

The tests use a fake `curl` and saved ESPN responses, so they need no `.env` and no internet connection:

```
brew install bats-core
bats tests
```

`tests/fixtures/mini/` is a two-team, two-week league small enough to check every expected number by hand. Week 1 includes a player eligible at both RB and WR, which a greedy "best player into each slot" lineup gets wrong.

## Usage

```
./ff check              # test your .env settings and ESPN connection
./ff roster             # your players by lineup slot
./ff week 11            # your week 11 matchup, player by player
./ff bench              # points left on the bench each week
./ff waivers            # free agents beating their projections
./ff standings          # league standings
./ff trends             # chart your weekly score against the league average
./ff trends chase       # chart one player's weekly points (any part of the name)
./ff whatif ppr         # replay the season at 1 point per catch (also: half, standard, or a number)
./ff roster --csv       # any report: save to exports/ instead of printing
./ff bench --fresh      # any report: ignore the 15-minute cache and refetch
./ff --help             # list all commands
```

### Example

```
$ ./ff check
Connected to champe + nav: 14 teams, 2026 season

$ ./ff roster
Roster: august 22 2026
Slot   Player            Pos   NFL  Status
QB     Caleb Williams    QB    CHI  QUESTIONABLE
RB     Kyren Williams    RB    LAR  ACTIVE
RB     Emmett Johnson    RB    KC   ACTIVE
WR     Ja'Marr Chase     WR    CIN  ACTIVE
WR     Matthew Golden    WR    GB   ACTIVE
TE     T.J. Hockenson    TE    MIN  ACTIVE
FLEX   Chris Olave       WR    NO   ACTIVE
D/ST   Jaguars D/ST      D/ST  JAX  ACTIVE
K      Jason Sanders     K     NYJ  ACTIVE
Bench  Jadarian Price    RB    SEA  ACTIVE
Bench  Jalen Coker       WR    CAR  ACTIVE
Bench  Deebo Samuel Sr.  WR    SF   ACTIVE
Bench  David Montgomery  RB    HOU  ACTIVE
Bench  Kaelon Black      RB    SF   ACTIVE
Bench  Eli Raridon       TE    NE   ACTIVE
Bench  Deshaun Watson    QB    CLE  ACTIVE
IR     Josh Jacobs       RB    GB   OUT
```

`ff bench` compares the lineup you started each week to the best lineup you could have started from the same roster:

```
$ ./ff bench
Points left on the bench
Week   Scored   Best possible  Left on bench
1      126.16   175.16         49.00
2      117.02   117.02         0.00
3      107.96   131.14         23.18
4      129.16   158.82         29.66
5      113.38   118.48         5.10
6      94.20    99.10          4.90
7      102.52   117.52         15.00
8      153.48   158.88         5.40
9      139.36   150.96         11.60
10     120.38   149.68         29.30
11     116.54   117.54         1.00
Total  1320.16  1494.30        174.14

```

## Roadmap

- [x] Set up repo, folder structure, and `ff --help`
- [x] Load config from `.env` and connect to ESPN (`ff check`)
- [x] Lookup tables for ESPN position, lineup slot, and NFL team IDs
- [x] `ff roster`
- [x] `ff week N`
- [x] `ff bench` (points left on the bench)
- [x] `ff waivers` (free agents beating projections)
- [x] `--csv` export
- [x] `ff standings` (built on a feature branch)
- [x] Response caching to cut down on repeated API calls (`--fresh` to bypass)
- [x] `ff trends`: ASCII charts of your weekly points, or one player's
- [x] Scoring "what-if": replay the season under PPR, half-PPR, standard, or any points per reception
- [x] Automated tests with bats-core that run offline against saved JSON fixtures (`bats tests`)

## Demo

[Video walkthrough](https://drive.google.com/file/d/1ujFdFHfN8hPT4bOdySN9a6e64SQ_kv9S/view?usp=sharing)
