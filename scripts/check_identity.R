# check_identity.R
# Verify data/reference/identity_evidence.csv against the pinned Stanford extract
# and Internet Archive caption pages (online or via --caption-dir DIRECTORY).

source(here::here("R", "config.R"))

stanford_digest <- "ef7366fe93d243adbb65690a27aa386a97a4ade3526930165562b8ff46b5f9a2"

check_metadata <- function(metadata_path, evidence) {
  checkmate::assert_file_exists(metadata_path)
  actual_sha <- digest::digest(file = metadata_path, algo = "sha256")
  if (!identical(actual_sha, stanford_digest)) {
    cli::cli_abort("Unexpected Stanford extract digest.", class = "who_digest_mismatch")
  }

  meta <- readr::read_csv(
    metadata_path,
    col_select = c("people", "screentime", "archive_id", "show", "date"),
    col_types = readr::cols(
      people = readr::col_character(),
      screentime = readr::col_double(),
      archive_id = readr::col_character(),
      show = readr::col_character(),
      date = readr::col_character()
    ),
    show_col_types = FALSE
  ) |>
    dplyr::filter(.data[["people"]] %in% unique(evidence[["name"]]))

  matched <- dplyr::left_join(
    evidence,
    meta,
    by = c("name" = "people", "archive_id" = "archive_id")
  )

  if (anyNA(matched[["date"]])) {
    cli::cli_abort("Missing broadcasts in Stanford metadata.", class = "who_missing_broadcast")
  }
  if (any(matched[["date"]] < study_start | matched[["date"]] > study_end)) {
    cli::cli_abort("Broadcast outside study period.", class = "who_outside_window")
  }
  if (any(matched[["screentime"]] <= 0)) {
    cli::cli_abort("Non-positive screen time in broadcast evidence.", class = "who_bad_duration")
  }
  invisible(matched)
}

check_caption_row <- function(name, archive_id, caption_fragment, caption_dir = NULL) {
  if (!is.null(caption_dir)) {
    html <- xml2::read_html(file.path(caption_dir, paste0(archive_id, ".html")))
  } else {
    Sys.sleep(1)
    html <- xml2::read_html(paste0("https://archive.org/details/", archive_id))
  }

  snippets <- rvest::html_elements(html, "div.snipin.nosel") |>
    rvest::html_text2()
  text <- paste(snippets, collapse = " ") |>
    stringr::str_to_lower() |>
    stringr::str_squish()

  if (!nzchar(text)) {
    cli::cli_abort("Missing captions for {.val {archive_id}}.", class = "who_missing_captions")
  }
  if (!is.na(caption_fragment) && nzchar(caption_fragment)) {
    if (!stringr::str_detect(text, stringr::fixed(caption_fragment))) {
      cli::cli_abort(
        "Caption fragment not found for {.val {archive_id}}.",
        class = "who_caption_mismatch"
      )
    }
  } else {
    surname <- tail(stringr::str_split_1(name, "\\s+"), 1L)
    if (stringr::str_detect(text, stringr::fixed(surname))) {
      cli::cli_abort(
        "Unexpected surname occurrence in {.val {archive_id}}.",
        class = "who_unexpected_surname"
      )
    }
  }
  invisible(TRUE)
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) < 1L) {
    cli::cli_abort(
      "Usage: Rscript scripts/check_identity.R <people_screentime.csv.gz> [--caption-dir DIR]"
    )
  }
  metadata_path <- args[[1L]]
  dir_idx <- match("--caption-dir", args)
  caption_dir <- if (!is.na(dir_idx) && dir_idx < length(args)) args[[dir_idx + 1L]] else NULL

  evidence <- readr::read_csv(
    evidence_file,
    col_types = readr::cols(.default = readr::col_character()),
    show_col_types = FALSE
  )

  check_metadata(metadata_path, evidence)
  purrr::pwalk(
    dplyr::select(evidence, "name", "archive_id", "caption_fragment"),
    check_caption_row,
    caption_dir = caption_dir
  )
  cli::cli_alert_success("Checked metadata and captions for {nrow(evidence)} programs.")
}
