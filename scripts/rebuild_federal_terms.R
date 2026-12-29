# rebuild_federal_terms.R
# Rebuild data/reference/federal_terms.csv from pinned, SHA-256-verified
# congress-legislators YAML files (online or via --source-dir DIRECTORY).

source(here::here("R", "config.R"))

legislators_commit <- "822fa5b2f30bf037fa50183970fc2438af710650"
legislators_base <- paste0(
  "https://raw.githubusercontent.com/unitedstates/congress-legislators/",
  legislators_commit,
  "/"
)

source_digests <- c(
  "legislators-current" = "778204960a84cbf08dd394293f20286d89b2e1a46a36dafebb20be1b4317f93b",
  "legislators-historical" = "c53981d867457bd4bdd2c9c46c7cf92d4165d12353212e15b9147b55134223bf",
  "executive" = "a2ab6d1043f9fb77cffc6ffe97f87d774c7dbdd82bd22919b33e7dba7cba12df"
)

read_roster_yaml <- function(source_name, source_dir = NULL) {
  filename <- paste0(source_name, ".yaml")
  if (!is.null(source_dir)) {
    path <- file.path(source_dir, filename)
    checkmate::assert_file_exists(path)
  } else {
    path <- tempfile(fileext = ".yaml")
    on.exit(unlink(path), add = TRUE)
    utils::download.file(paste0(legislators_base, filename), path, mode = "wb", quiet = TRUE)
  }

  actual_sha <- digest::digest(file = path, algo = "sha256")
  expected_sha <- unname(source_digests[[source_name]])
  if (!identical(actual_sha, expected_sha)) {
    cli::cli_abort(
      "Unexpected SHA-256 for {.file {filename}}: got {.val {actual_sha}}.",
      class = "who_digest_mismatch"
    )
  }
  yaml::read_yaml(path)
}

build_federal_terms <- function(source_dir = NULL) {
  rows <- purrr::map(
    names(source_digests),
    \(source_name) {
      roster <- read_roster_yaml(source_name, source_dir = source_dir)
      purrr::map(
        roster,
        \(person) {
          ids <- person[["id"]]
          nm <- person[["name"]]
          full_name <- nm[["official_full"]] %||% paste(nm[["first"]], nm[["last"]])
          fec_str <- paste(unlist(ids[["fec"]] %||% character(0)), collapse = "|")

          purrr::map(
            person[["terms"]],
            \(term) {
              if (term[["start"]] > study_end || term[["end"]] <= study_start) {
                return(NULL)
              }
              tibble::tibble(
                govtrack = as.integer(ids[["govtrack"]]),
                bioguide_id = ids[["bioguide"]] %||% NA_character_,
                fec = fec_str,
                full_name = full_name,
                title = ids[["wikipedia"]] %||% NA_character_,
                office = term[["type"]],
                start = term[["start"]],
                end = term[["end"]]
              )
            }
          ) |>
            purrr::list_rbind()
        }
      ) |>
        purrr::list_rbind()
    }
  ) |>
    purrr::list_rbind()

  dplyr::arrange(rows, .data[["govtrack"]], .data[["start"]], .data[["office"]])
}

parse_source_dir <- function(args) {
  idx <- match("--source-dir", args)
  if (is.na(idx) || idx == length(args)) {
    return(NULL)
  }
  args[[idx + 1L]]
}

if (sys.nframe() == 0L) {
  source_dir <- parse_source_dir(commandArgs(trailingOnly = TRUE))
  terms <- build_federal_terms(source_dir = source_dir)
  readr::write_csv(terms, terms_file, na = "")
  n_people <- dplyr::n_distinct(terms[["govtrack"]])
  cli::cli_alert_success(
    "Wrote {.file data/reference/federal_terms.csv}: {nrow(terms)} terms, {n_people} people"
  )
}
