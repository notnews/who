# Configuration: paths, labels, and study-window constants shared by every script.

raw_dir <- here::here("data", "raw")
reference_dir <- here::here("data", "reference")
build_dir <- here::here("data", "build")
figure_dir <- here::here("figs")

sctvna_file <- file.path(raw_dir, "sctvna.csv")
voteview_file <- file.path(raw_dir, "HSall_members.csv")
dime_legacy_file <- file.path(raw_dir, "dime_recipients_1979_2014.csv")
dime_current_file <- file.path(raw_dir, "dime_cong_elections_current.csv")

crosswalk_file <- file.path(reference_dir, "name_to_icpsr.csv")
terms_file <- file.path(reference_dir, "federal_terms.csv")
review_file <- file.path(reference_dir, "identity_review.csv")
evidence_file <- file.path(reference_dir, "identity_evidence.csv")

screen_time_csv <- file.path(build_dir, "screen_time.csv")
screen_time_rds <- file.path(build_dir, "screen_time.rds")

study_start <- "2010-01-01"
study_end <- "2020-08-01"

score_labels <- c(
  nominate_dim1 = "Voteview NOMINATE",
  recipient_cfscore = "DIME recipient CFscore",
  contributor_cfscore = "DIME contributor CFscore"
)

office_labels <- c(
  rep = "House",
  sen = "Senate",
  prez = "President",
  viceprez = "Vice President",
  "rep,sen" = "House and Senate",
  "rep,viceprez" = "House and Vice President"
)

chamber_labels <- c(
  House = "House only",
  Senate = "Senate only"
)
