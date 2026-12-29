# 05_compare_review.R
# Print the sample and score comparisons documented in docs/identity_review.md,
# separating broadcast review changes from the FEC crosswalk lookup in DIME.

source(here::here("R", "config.R"))
source(here::here("R", "screen_time.R"))

scenarios <- tibble::tribble(
  ~label, ~reviewed, ~use_fec,
  "Original proposals", FALSE, FALSE,
  "Broadcast review", TRUE, FALSE,
  "Broadcast review and FEC lookup", TRUE, TRUE
)

purrr::pwalk(
  scenarios,
  \(label, reviewed, use_fec) {
    cli::cli_h1("{label}")
    data <- build_screen_time(reviewed = reviewed, use_fec = use_fec)

    print(summarize_service(data), n = Inf)

    proposed <- !is.na(data[["icpsr"]])
    linked <- !is.na(data[["service"]])
    groups <- list(
      "Original proposals" = proposed,
      "Proposals and additions" = proposed | linked,
      "Roster matches" = linked
    )

    purrr::iwalk(
      groups,
      \(mask, group_name) {
        mins <- sort(data[["minutes"]][mask], decreasing = TRUE)
        top50_share <- 100 * sum(utils::head(mins, 50L)) / sum(mins)
        min_fmt <- scales::comma(sum(mins))
        share_fmt <- sprintf("%.2f%%", top50_share)
        cli::cli_inform(
          "{group_name} | {length(mins)} names | {min_fmt} min | top 50 {share_fmt}"
        )
      }
    )

    scores <- summarize_scores(data) |>
      dplyr::mutate(
        dplyr::across(
          c("mean_abs_score", "minute_weighted_abs_score"),
          \(x) round(x, 3L)
        )
      )
    print(scores, n = Inf)
  }
)
