# Figure style shared with know_hidden, quota_spending, and unreadable_news.

accent_color <- "#08519C"
muted_color <- "grey55"
ink_color <- "grey20"

theme_paper <- function() {
  ggplot2::theme_minimal(base_size = 11, base_family = "sans") +
    ggplot2::theme(
      panel.grid.minor = ggplot2::element_blank(),
      panel.grid.major.y = ggplot2::element_blank(),
      strip.text = ggplot2::element_text(face = "bold", hjust = 0),
      plot.caption = ggplot2::element_text(hjust = 0, color = muted_color),
      plot.title.position = "plot",
      plot.title = ggplot2::element_text(face = "bold", color = ink_color),
      plot.subtitle = ggplot2::element_text(color = ink_color)
    )
}

save_figure <- function(plot, name, width = 7, height = 4) {
  checkmate::assert_string(name, min.chars = 1)
  checkmate::assert_number(width, lower = 1, finite = TRUE)
  checkmate::assert_number(height, lower = 1, finite = TRUE)

  dir.create(figure_dir, recursive = TRUE, showWarnings = FALSE)
  path <- file.path(figure_dir, paste0(name, ".png"))
  # Pin ragg so rendered PNGs do not drift across graphics devices.
  ggplot2::ggsave(
    filename = path,
    plot = plot,
    device = ragg::agg_png,
    width = width,
    height = height,
    dpi = 180,
    bg = "white"
  )
  cli::cli_alert_success("Wrote {.file figs/{name}.png}")
  invisible(path)
}
