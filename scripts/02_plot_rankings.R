# 02_plot_rankings.R
# Plot the 50 most visible names with proposed IDs, with and without Trump and Obama.
# Writes figs/top50.png and figs/top50_without_trump_obama.png.

source(here::here("R", "config.R"))
source(here::here("R", "screen_time.R"))
source(here::here("R", "theme.R"))

# 1. Load linked screen-time data ---

people <- readRDS(screen_time_rds)
assigned <- people |>
  dplyr::filter(!is.na(.data[["icpsr"]])) |>
  dplyr::arrange(dplyr::desc(.data[["minutes"]]), .data[["name"]])

# 2. Plot helper ---

plot_top_names <- function(pool, title, filename) {
  top <- pool |>
    dplyr::slice_head(n = 50L) |>
    dplyr::mutate(
      label = display_name(.data[["name"]]),
      label = forcats::fct_rev(forcats::fct_inorder(.data[["label"]]))
    )

  total_minutes <- sum(pool[["minutes"]])
  top_share <- sum(top[["minutes"]]) / total_minutes
  subtitle <- sprintf(
    "Of %s names with proposed IDs, these 50 account for %.2f%% of %s person-minutes.",
    scales::comma(nrow(pool)),
    100 * top_share,
    scales::comma(total_minutes)
  )
  cli::cli_inform("{title}: {subtitle}")

  max_x <- max(top[["minutes"]])

  p <- ggplot2::ggplot(top, ggplot2::aes(x = .data[["minutes"]], y = .data[["label"]])) +
    ggplot2::geom_segment(
      ggplot2::aes(x = 0, xend = .data[["minutes"]], yend = .data[["label"]]),
      color = "grey85",
      linewidth = 0.5
    ) +
    ggplot2::geom_point(color = accent_color, size = 2.0) +
    ggplot2::geom_text(
      ggplot2::aes(label = scales::comma(.data[["minutes"]])),
      hjust = -0.2,
      size = 2.8,
      color = ink_color
    ) +
    ggplot2::scale_x_continuous(
      labels = scales::label_comma(),
      limits = c(0, max_x * 1.15),
      expand = ggplot2::expansion(mult = c(0, 0.02))
    ) +
    ggplot2::labs(
      title = title,
      subtitle = subtitle,
      x = "Estimated screen time (person-minutes)",
      y = NULL
    ) +
    theme_paper()

  save_figure(p, filename, width = 8.5, height = 11.5)
}

# 3. Export ranking figures ---

plot_top_names(
  assigned,
  title = "Top 50 by screen time",
  filename = "top50"
)

plot_top_names(
  dplyr::filter(assigned, !(.data[["name"]] %in% c("donald trump", "barack obama"))),
  title = "Top 50 by screen time excluding Trump and Obama",
  filename = "top50_without_trump_obama"
)
