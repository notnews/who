# Linkage rules and figure definitions

[scripts/01_prepare_screen_time.R](../scripts/01_prepare_screen_time.R) builds `data/build/screen_time.csv` (and `.rds`) from all 1,489 Stanford names using pure helpers in [R/screen_time.R](../R/screen_time.R). One person-minute is one person on screen for one minute; when two people appear together, each can contribute a minute.

| Status | Names | Person-minutes |
|---|---:|---:|
| Presenter | 264 | 3,665,726 |
| No proposed ID | 834 | 1,646,071 |
| ID not found | 3 | 18,669 |
| Committee | 2 | 14,446 |
| DIME only | 98 | 313,940 |
| No term for proposed ID | 35 | 165,050 |
| Name mismatch | 2 | 4,752 |
| Ambiguous name | 1 | 1,145 |
| Conflicting evidence | 2 | 1,711 |
| Roster match | 248 | 1,173,471 |
| Total | 1,489 | 7,004,981 |

## How we check the proposed IDs

1. Match the [manual crosswalk](../data/reference/name_to_icpsr.csv) to Stanford on both name and minutes, after reversing a Latin-1/Windows-1252 encoding mismatch on one character (`nikol švantnerová`). Require exactly one crosswalk row per nonpresenter and trim spaces from proposed IDs. The historical column name `icpsr` includes campaign IDs as well as legislator IDs. The [broadcast review](identity_review.md) records additions, replacements, and exclusions separately. The output retains each original ID in `icpsr` and records the review decision in `decision`.
2. Link a proposed Voteview ID through the congressional Bioguide ID, or link a Federal Election Commission ID directly to the [term records](../data/reference/federal_terms.csv). Donald Trump has no Bioguide ID in these sources; we match Voteview's presidential record `99912` for `TRUMP, Donald John` to GovTrack `412733` in the executive roster. Each term must overlap January 1, 2010 through August 1, 2020. The House group includes delegates.
3. Require the TV name to match a unique person in that roster across the roster's full name and Wikipedia title and Voteview's full and first-plus-last names. Normalization ignores capitalization, punctuation, accents, single initials, parenthetical text, and `Jr.`/`Sr.`.
4. Keep unmatched minutes in the file. "No term for proposed ID" applies to the proposed record, even if someone else with that name held office (for example, David Brooks's proposed ID points to someone who died in 1838; two Patrick Murphys served in Congress during the window). We do not substitute IDs by name alone.
5. Keep all offices held during the period together for one person. DIME's [codebook](../data/raw/dime_codebook_v2.pdf) (p. 8) defines `seat` as the office sought, so a candidacy cannot establish service. Committees and DIME-only links receive neither an office nor an ideology score.

The original 388 proposals define the top-50 plots ([scripts/02_plot_rankings.R](../scripts/02_plot_rankings.R)). The office chart ([scripts/03_plot_service.R](../scripts/03_plot_service.R)) also includes the three additions from the review.

## Scores and figures

We use Voteview's first NOMINATE dimension (`nominate_dim1`) and DIME's recipient and contributor CFscores (`recipient_cfscore`, `contributor_cfscore`). We take DIME's recipient file through 2014 and congressional elections after 2014 through 2018, strip the `nominee` suffix from DIME IDs, and exclude committees (`federal:committee`, `state:committee`, `federal:527`). Within each ID, we take the latest nonmissing value of each score separately and abort on conflicting values in the same period.

Where the ID used for linkage has no DIME candidacy, we check unique Federal Election Commission IDs from the service roster, using an alternative only when the ID maps to a single roster member and exactly one such ID for that member appears among DIME candidates.

[scripts/04_plot_ideology.R](../scripts/04_plot_ideology.R) logs sample counts, person-minutes, and mean absolute scores, and renders the 3 × 3 ECDF figure (`figs/ideology.png`). The House-only and Senate-only panels exclude people who served in more than one listed office.
