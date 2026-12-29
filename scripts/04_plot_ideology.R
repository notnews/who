# 04_plot_ideology.R
# Compare equal-weighted and minute-weighted empirical CDFs across Voteview and DIME scores.
# Writes figs/ideology.png and logs mean absolute score summaries.

source(here::here("R", "config.R"))
source(here::here("R", "screen_time.R"))
source(here::here("R", "theme.R"))

# 1. Load linked screen-time data and log summary ---

people <- readRDS(screen_time_rds)

cli::cli_h1("Mean absolute ideology scores")
summary_tbl <- summarize_scores(people) |>
  dplyr::mutate(
    dplyr::across(
      c("mean_abs_score", "minute_weighted_abs_score"),
      \(x) round(x, 3L)
    )
  )
print(summary_tbl, n = Inf)

# 2. Build ECDF curves for each score x service panel ---

panel_groups <- c(
  all = "All roster matches",
  House = "House only",
  Senate = "Senate only"
)

build_panel_curves <- function(measure, measure_label) {
  available <- dplyr::filter(people, !is.na(.data[[measure]]))
  limits <- if (measure == "nominate_dim1") c(-1, 1) else c(-2, 2)

  if (any(available[[measure]] < limits[1L] | available[[measure]] > limits[2L])) {
    cli::cli_abort(
      "Scores outside the graph range for {.field {measure}}.",
      class = "who_score_out_of_range"
    )
  }

  purrr::imap(
    panel_groups,
    \(group_label, group_key) {
      sample <- if (group_key == "all") {
        available
      } else {
        dplyr::filter(available, .data[["service"]] == group_key)
      }

      unweighted <- compute_ecdf_curve(sample[[measure]]) |>
        dplyr::mutate(series = "Share of names")
      weighted <- compute_ecdf_curve(sample[[measure]], weights = sample[["minutes"]]) |>
        dplyr::mutate(series = "Share of screen minutes")

      dplyr::bind_rows(unweighted, weighted) |>
        dplyr::mutate(
          measure_label = measure_label,
          group_label = group_label,
          panel_stats = sprintf(
            "%s names · %s minutes",
            scales::comma(nrow(sample)),
            scales::comma(sum(sample[["minutes"]]))
          ),
          x_min = limits[1L],
          x_max = limits[2L]
        )
    }
  ) |>
    purrr::list_rbind()
}

curves <- purrr::imap(score_labels, \(label, col) build_panel_curves(col, label)) |>
  purrr::list_rbind() |>
  dplyr::mutate(
    measure_label = factor(.data[["measure_label"]], levels = unname(score_labels)),
    group_label = factor(.data[["group_label"]], levels = unname(panel_groups)),
    series = factor(.data[["series"]], levels = c("Share of names", "Share of screen minutes"))
  )

panel_notes <- curves |>
  dplyr::distinct(.data[["measure_label"]], .data[["group_label"]], .data[["panel_stats"]])

# 3. Render 3 x 3 faceted ECDF figure ---

p <- ggplot2::ggplot(
  curves,
  ggplot2::aes(
    x = .data[["x"]],
    y = .data[["y"]],
    color = .data[["series"]],
    linetype = .data[["series"]]
  )
) +
  ggplot2::geom_step(linewidth = 0.75) +
  ggplot2::geom_text(
    data = panel_notes,
    ggplot2::aes(x = -Inf, y = 1.0, label = .data[["panel_stats"]]),
    inherit.aes = FALSE,
    hjust = -0.05,
    vjust = 1.15,
    size = 2.8,
    color = muted_color
  ) +
  ggplot2::facet_grid(
    rows = ggplot2::vars(.data[["measure_label"]]),
    cols = ggplot2::vars(.data[["group_label"]]),
    scales = "free_x"
  ) +
  ggplot2::scale_y_continuous(
    labels = scales::label_percent(accuracy = 1),
    breaks = c(0, 0.25, 0.5, 0.75, 1),
    limits = c(0, 1.04)
  ) +
  ggplot2::scale_color_manual(
    values = c(
      "Share of names" = muted_color,
      "Share of screen minutes" = accent_color
    )
  ) +
  ggplot2::scale_linetype_manual(
    values = c(
      "Share of names" = "dashed",
      "Share of screen minutes" = "solid"
    )
  ) +
  ggplot2::labs(
    title = "How does screen time vary with ideology?",
    subtitle = paste(
      "Each panel shows the share at or below each score",
      "among roster matches with a recorded score."
    ),
    x = "Ideology score",
    y = NULL,
    color = NULL,
    linetype = NULL,
    caption = paste(
      "House only and Senate only exclude names with multiple offices.",
      "Scores and samples differ across rows."
    )
  ) +
  theme_paper() +
  ggplot2::theme(
    panel.grid.major.y = ggplot2::element_line(color = "grey90", linewidth = 0.35),
    panel.grid.major.x = ggplot2::element_blank(),
    legend.position = "top",
    legend.justification = "left",
    panel.spacing = grid::unit(1.0, "lines")
  )

save_figure(p, "ideology", width = 10.5, height = 8.0)
