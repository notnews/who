# 01_prepare_screen_time.R
# Build the linked politician screen-time dataset from Stanford, Voteview, DIME,
# federal service terms, and broadcast identity review records.
# Writes data/build/screen_time.csv and data/build/screen_time.rds.

source(here::here("R", "config.R"))
source(here::here("R", "screen_time.R"))

# 1. Build linked dataset ---

dir.create(build_dir, recursive = TRUE, showWarnings = FALSE)

people <- build_screen_time(reviewed = TRUE, use_fec = TRUE)

readr::write_csv(people, screen_time_csv, na = "")
saveRDS(people, screen_time_rds, compress = FALSE)

cli::cli_alert_success("Wrote {.file data/build/screen_time.csv} ({nrow(people)} rows)")

# 2. Log linkage and service diagnostics ---

cli::cli_h1("By link status")
status_summary <- people |>
  dplyr::summarise(
    names = dplyr::n(),
    minutes = sum(.data[["minutes"]]),
    .by = "status"
  ) |>
  dplyr::arrange(.data[["status"]])
print(status_summary, n = Inf)

cli::cli_h1("By federal service")
print(summarize_service(people), n = Inf)
