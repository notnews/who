# 03_plot_service.R
# Plot estimated person-minutes by federal office in the linked sample.
# Writes figs/service.png.

source(here::here("R", "config.R"))
source(here::here("R", "screen_time.R"))
source(here::here("R", "theme.R"))

# 1. Summarize screen time by federal service ---

people <- readRDS(screen_time_rds)
service_df <- summarize_service(people) |>
  dplyr::mutate(
    service_label = sprintf(
      "%s (n = %s)",
      .data[["service_group"]],
      scales::comma(.data[["names"]])
    ),
    service_label = forcats::fct_rev(forcats::fct_inorder(.data[["service_label"]]))
  )

base_count <- sum(!is.na(people[["icpsr"]]))
added_count <- sum(service_df[["names"]]) - base_count
total_minutes <- sum(service_df[["minutes"]])

subtitle <- sprintf(
  "%s proposals + %s additions · %s person-minutes · January 2010 through August 1, 2020",
  scales::comma(base_count),
  scales::comma(added_count),
  scales::comma(total_minutes)
)

# 2. Build and save figure ---

max_x <- max(service_df[["minutes"]])

p <- ggplot2::ggplot(
  service_df,
  ggplot2::aes(x = .data[["minutes"]], y = .data[["service_label"]])
) +
  ggplot2::geom_hline(yintercept = 1.5, color = muted_color, linewidth = 0.35) +
  ggplot2::geom_segment(
    ggplot2::aes(x = 0, xend = .data[["minutes"]], yend = .data[["service_label"]]),
    color = "grey85",
    linewidth = 0.7
  ) +
  ggplot2::geom_point(color = accent_color, size = 3.0) +
  ggplot2::geom_text(
    ggplot2::aes(label = scales::comma(.data[["minutes"]])),
    hjust = -0.2,
    size = 3.2,
    color = ink_color
  ) +
  ggplot2::scale_x_continuous(
    labels = scales::label_comma(),
    limits = c(0, max_x * 1.18),
    expand = ggplot2::expansion(mult = c(0, 0.02))
  ) +
  ggplot2::labs(
    title = "Screen time by federal office in the linked sample",
    subtitle = subtitle,
    x = "Estimated screen time (person-minutes)",
    y = NULL,
    caption = "A name's total can include appearances outside the term. Each name counts once."
  ) +
  theme_paper()

save_figure(p, "service", width = 8.5, height = 4.6)
