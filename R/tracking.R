#' Read eye tracking data
#'
#' Reads the files that the Eye Tracking (Webgazer) component of Task
#' Builder 2 saves for each trial. 'Gorilla' does not put these recordings in
#' the main export but in files of their own, named like
#' `123456-3-9100037-task-ab12-50000037-collection-10-2.csv` (gaze) and
#' `...-calibration-1-2.csv` (calibration).
#'
#' Positions are given in normalised coordinates: `0` to `1` across the
#' area of the task, with the origin at the bottom left, as in the export.
#' Raw coordinates in pixels are kept as `x_raw` and `y_raw`, but they depend
#' on the participant's screen. Predictions outside the area of the task,
#' below `0` or above `1`, are kept; webcam eye tracking produces them when
#' participants look away or the prediction is poor.
#'
#' Each gaze sample is assigned to the zone of the screen it falls in. When
#' zones overlap, the smallest zone containing the sample wins. Use `zones`
#' to test only some zones, for example the pictures of a visual world task
#' and not the response buttons placed on them.
#'
#' The recordings do not say which task they belong to or, for gaze data, the
#' name of the screen. Pass the main export of the same version as `x` to add
#' `task_name` and `screen`, so that the samples can be joined to
#' [gorilla_trials()] by `participant_private_id`, `tree_node_key`, `display`,
#' `trial` and `screen`.
#'
#' Recordings saved again from a spreadsheet program are read like the main
#' export: with semicolons or tabs as separators, with decimal commas, in the
#' Windows-1252 encoding (with a warning) or as UTF-16 with a byte order mark.
#' If the spreadsheet program rounded the timestamps, a warning says that the
#' times are wrong; `elapsed` is not affected. A recording that is in `path`
#' more than once, as after copying a download, is read once, with a warning.
#'
#' @param path Paths to folders, CSV files or ZIP archives. Folders and ZIP
#'   archives are searched recursively for files whose names contain
#'   `-collection-` or `-calibration-`. CSV files named directly are read
#'   whatever their name.
#' @param x Optional `gorilla_data` object from [read_gorilla()] of the same
#'   experiment, used to add the task and screen names.
#' @param zones Names of the zones to assign samples to. All by default. A
#'   name that no zone has gives a warning.
#' @param quiet If `TRUE`, no message about files that could not be used is
#'   shown.
#'
#' @return An object of class `gorilla_eyetracking`: a list with
#' \describe{
#'   \item{gaze}{One row per gaze sample, with the participant, node, task,
#'     spreadsheet, trial and screen, the kind of sample (`type`, usually
#'     `"prediction"`), the time of the sample in UTC
#'     (`time`), the time since the start of the recording in milliseconds
#'     (`elapsed`), the predicted gaze position (`x`, `y`, `x_raw`, `y_raw`)
#'     and the zone it falls in (`zone_id`, `zone_name`).}
#'   \item{zones}{One row per zone and recording, with the object ID
#'     (`zone_id`), the name, and the edges `left`, `right`, `bottom` and
#'     `top` in normalised coordinates.}
#'   \item{calibration}{One row per calibration point and attempt, with the
#'     outcome of the attempt (`"succeeded"`, `"failed - retrying"` or
#'     `"failed - max failures"`), the position of the point, the centre and
#'     standard deviation of the gaze predictions while the participant
#'     looked at it, and `error`, the distance between point and centre,
#'     all in normalised coordinates.
#'     Attempts that ended before any point was measured have one row with
#'     missing point values.}
#'   \item{files}{One row per file read, with its kind and number of rows.}
#' }
#'
#' @seealso [read_mousetracking()] for the Mouse Tracking component.
#'
#' @examples
#' g <- read_gorilla(gorilla_example(), quiet = TRUE)
#' eye <- read_eyetracking(gorilla_example(), x = g)
#' eye
#' eye$gaze
#' eye$calibration
#' table(eye$gaze$trial, eye$gaze$zone_name, useNA = "ifany")
#' @export
read_eyetracking <- function(path, x = NULL, zones = NULL, quiet = FALSE) {
  parts <- read_tracking(path, "-(collection|calibration)-", c("collection", "calibration"),
                         x, zones, quiet)
  gaze <- NULL
  zone_table <- NULL
  if (!is.null(parts$collection)) {
    zone_table <- tracking_zones(parts$collection, x)
    gaze <- parts$collection |>
      tracking_samples(x, zone_table, zones,
                       c("predicted_gaze_x_normalised", "predicted_gaze_y_normalised",
                         "predicted_gaze_x", "predicted_gaze_y")) |>
      dplyr::rename(time = timestamp) |>
      dplyr::mutate(time = as_time(time))
  }
  out <- list(
    gaze = gaze,
    zones = zone_table,
    calibration = if (!is.null(parts$calibration)) calibration_points(parts$calibration, x),
    files = parts$files
  )
  class(out) <- "gorilla_eyetracking"
  out
}

#' Read mouse tracking data
#'
#' Reads the files that the Mouse Tracking component of Task Builder 2 saves
#' for each trial. 'Gorilla' does not put these recordings in the main export
#' but in files of their own, named like
#' `123456-3-9100037-task-ab12-50000037-mousetracking-10-2.csv`.
#'
#' Positions are given in normalised coordinates: `0` to `1` across the area
#' of the task, with the origin at the bottom left, as in the export. Raw
#' coordinates in pixels are kept as `x_raw` and `y_raw`; in these, as
#' recorded by the browser, `y` counts from the top of the window.
#'
#' Zones, the main export passed as `x` and recordings saved again from a
#' spreadsheet program are handled as in [read_eyetracking()].
#'
#' @inheritParams read_eyetracking
#' @param path Paths to folders, CSV files or ZIP archives. Folders and ZIP
#'   archives are searched recursively for files whose names contain
#'   `-mousetracking-`. CSV files named directly are read whatever their name.
#'
#' @return An object of class `gorilla_mousetracking`: a list with
#' \describe{
#'   \item{mouse}{One row per sample, with the participant, node, task,
#'     spreadsheet, trial and screen, the kind of sample (`type`, usually
#'     `"mouse"`), a timer of the browser in milliseconds (`timestamp`, not
#'     a date), the time since the start of the recording in
#'     milliseconds (`elapsed`), the position of the pointer (`x`, `y`,
#'     `x_raw`, `y_raw`) and the zone it is in (`zone_id`, `zone_name`).}
#'   \item{zones, files}{As in [read_eyetracking()].}
#' }
#'
#' @seealso [read_eyetracking()] for the Eye Tracking component.
#'
#' @examples
#' g <- read_gorilla(gorilla_example(), quiet = TRUE)
#' mouse <- read_mousetracking(gorilla_example(), x = g)
#' mouse
#' mouse$mouse
#' @export
read_mousetracking <- function(path, x = NULL, zones = NULL, quiet = FALSE) {
  parts <- read_tracking(path, "-mousetracking-", "mousetracking", x, zones, quiet)
  zone_table <- tracking_zones(parts$mousetracking, x)
  mouse <- parts$mousetracking |>
    tracking_samples(x, zone_table, zones, c("x_normalised", "y_normalised", "x_raw", "y_raw"))
  out <- list(mouse = mouse, zones = zone_table, files = parts$files)
  class(out) <- "gorilla_mousetracking"
  out
}

read_tracking <- function(path, pattern, kinds, x, zones, quiet) {
  if (!is.null(x)) check_gorilla(x)
  check_names(zones, "zones")
  check_flag(quiet, "quiet")
  tmp <- tempfile("silverback")
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  files <- find_gorilla_files(path, tmp, pattern = paste0(pattern, ".*\\.csv$"))
  if (length(files) == 0L) {
    stop("No ", paste(kinds, collapse = " or "), " files found in `path`.", call. = FALSE)
  }
  copy <- recording_copies(files)
  if (any(copy)) {
    warning(plural(sum(copy), "recording"), " found more than once and read only once: ",
            files[copy] |> basename() |> unique() |> first_few(3L), call. = FALSE)
    files <- files[!copy]
  }
  formats <- lapply(files, file_format)
  encoding <- purrr::map_chr(formats, "encoding")
  converted <- encoding != "UTF-8"
  latin <- files[encoding == "windows-1252"]
  if (length(latin)) warn_encoding(latin)
  header <- formats |> purrr::map_chr(\(f) paste(f$delim, f$first, sep = "\r"))
  header[converted] <- files[converted]
  groups <- split(files, header)
  read <- purrr::map(groups, \(fs) {
    format <- formats[[match(fs[1L], files)]]
    d <- read_delim_chr(fs, format, id = "file")
    bad <- nrow(readr::problems(d))
    if (bad) {
      warning(plural(bad, "line"), " with the wrong number of columns in ",
              plural(length(fs), "recording"), " starting with ",
              basename(fs[1L]), ". Files may have been edited or cut off.", call. = FALSE)
    }
    d <- d |>
      dplyr::rename_with(clean_names, -file) |>
      dplyr::mutate(file = file_names(fs, file))
    if (!"participant_private_id" %in% names(d)) return(d)
    known <- !is.na(d$participant_private_id)
    warn_unidentified(!known & !is.na(col_of(d, "type")), d$file)
    d <- d[known, ]
    warn_rounded(col_of(d, "timestamp"), d$file)
    d
  })
  kind <- purrr::map_chr(read, tracking_kind)
  info <- seq_along(read) |>
    purrr::map(\(i) {
      tibble::tibble(file = basename(groups[[i]]), kind = kind[[i]]) |>
        dplyr::left_join(dplyr::count(read[[i]], file, name = "rows"), by = "file") |>
        dplyr::mutate(rows = dplyr::coalesce(rows, 0L))
    }) |>
    dplyr::bind_rows()
  unused <- info$file[!info$kind %in% kinds | info$rows == 0L]
  if (length(unused) && !quiet) {
    message("Skipped ", plural(length(unused), "file"), " without ",
            paste(kinds, collapse = " or "), " data: ", first_few(unused))
  }
  out <- kinds |>
    purrr::set_names() |>
    purrr::map(\(k) {
      rows <- bind(read[kind == k])
      if (is.null(rows)) rows else dplyr::arrange(rows, file)
    })
  if (all(purrr::map_lgl(out, is.null))) {
    stop("No ", paste(kinds, collapse = " or "), " data found in `path`.", call. = FALSE)
  }
  out$files <- info |> dplyr::arrange(kind, file)
  out
}

count_rows <- function(file) {
  bytes <- read_bytes(file)
  newline <- as.raw(10L)
  lines <- sum(bytes == newline) + (length(bytes) > 0L && bytes[length(bytes)] != newline)
  max(lines - 1L, 0L)
}

recording_copies <- function(files) {
  same <- files |> tools::md5sum() |> duplicated()
  same[same] <- purrr::map_int(files[same], count_rows) > 0L
  same | duplicated(basename(files))
}

file_names <- function(fs, id) {
  if (length(fs) == 1L) return(rep(basename(fs), length(id)))
  rows <- purrr::map_int(fs, count_rows)
  if (sum(rows) == length(id)) rep(basename(fs), rows) else basename(id)
}

tracking_samples <- function(d, x, zone_table, zones, positions) {
  s <- d |> dplyr::filter(!type %in% "zone")
  num <- function(col) as_num(col_of(s, col))
  tracking_keys(s, x) |>
    dplyr::mutate(type = as.character(col_of(s, "type")),
                  timestamp = num("timestamp"),
                  elapsed = num("elapsed"),
                  x = num(positions[1L]),
                  y = num(positions[2L]),
                  x_raw = num(positions[3L]),
                  y_raw = num(positions[4L])) |>
    assign_zones(zone_table, zones)
}

tracking_kind <- function(d) {
  cols <- names(d)
  if (!"participant_private_id" %in% cols || !"type" %in% cols) return("unknown")
  if ("x_of_point_normalised" %in% cols) return("calibration")
  if ("predicted_gaze_x_normalised" %in% cols) return("collection")
  if (all(c("x_normalised", "unique_id") %in% cols)) return("mousetracking")
  "unknown"
}

tracking_keys <- function(d, x = NULL) {
  keys <- tibble::tibble(
    participant_private_id = as.character(col_of(d, "participant_private_id")),
    experiment_version = as_num(col_of(d, "experiment_version")),
    tree_node_key = as.character(col_of(d, "tree_node_key")),
    task_name = NA_character_,
    spreadsheet = as.character(col_of(d, "spreadsheet")),
    spreadsheet_index = as_num(col_of(d, "spreadsheet_index")),
    display = as.character(col_of(d, "display")),
    trial = as_num(col_of(d, "trial_number", "trial_count")),
    screen = as.character(col_of(d, "screen")),
    screen_id = as.character(col_of(d, "screen_id")),
    file = d$file
  )
  add_task_info(keys, x)
}

add_task_info <- function(keys, x) {
  tasks <- if (!is.null(x)) x$tasks
  if (is.null(tasks) || nrow(keys) == 0L) return(keys)
  text <- function(col) as.character(col_of(tasks, col))
  ref <- tibble::tibble(experiment_version = as_num(col_of(tasks, "experiment_version")),
                        tree_node_key = text("tree_node_key"), task = text("task_name"),
                        screen_id = text("screen_id"), screen_name = text("screen"))
  nodes <- ref |>
    dplyr::filter(!is.na(task)) |>
    dplyr::distinct(experiment_version, tree_node_key, .keep_all = TRUE) |>
    dplyr::select(experiment_version, tree_node_key, task)
  screens <- ref |>
    dplyr::filter(!is.na(screen_id), !is.na(screen_name)) |>
    dplyr::distinct(experiment_version, tree_node_key, screen_id, .keep_all = TRUE) |>
    dplyr::select(-task)
  keys |>
    dplyr::left_join(nodes, by = c("experiment_version", "tree_node_key")) |>
    dplyr::left_join(screens, by = c("experiment_version", "tree_node_key", "screen_id")) |>
    dplyr::mutate(task_name = dplyr::coalesce(task_name, task),
                  screen = dplyr::coalesce(screen, screen_name)) |>
    dplyr::select(-task, -screen_name)
}

tracking_zones <- function(d, x = NULL) {
  z <- d |> dplyr::filter(type %in% "zone")
  num <- function(...) as_num(col_of(z, ...))
  left <- num("zone_x_normalised", "x_normalised")
  top <- num("zone_y_normalised", "y_normalised")
  tracking_keys(z, x) |>
    dplyr::mutate(zone_id = as.character(col_of(z, "zone_uid", "unique_id")),
                  zone_name = as.character(col_of(z, "zone_name", "name")),
                  left = left,
                  right = left + num("zone_w_normalised", "w_normalised"),
                  bottom = top - num("zone_h_normalised", "h_normalised"),
                  top = top) |>
    dplyr::distinct(file, zone_id, .keep_all = TRUE)
}

assign_zones <- function(samples, zone_table, names = NULL) {
  unknown <- setdiff(names, zone_table$zone_name)
  if (length(unknown)) {
    warning("No zone in the recordings is named ", paste(unknown, collapse = ", "), ".",
            call. = FALSE)
  }
  samples <- samples |> dplyr::mutate(zone_id = NA_character_, zone_name = NA_character_)
  if (is.null(zone_table) || nrow(zone_table) == 0L || nrow(samples) == 0L) return(samples)
  z <- zone_table |>
    dplyr::filter(is.null(names) | zone_name %in% names,
                  !is.na(left), !is.na(right), !is.na(bottom), !is.na(top)) |>
    dplyr::transmute(file, hit_id = zone_id, hit_name = zone_name, left, right, bottom, top,
                     area = (right - left) * (top - bottom))
  hits <- samples |>
    dplyr::transmute(.row = dplyr::row_number(), file, px = x, py = y) |>
    dplyr::filter(!is.na(px), !is.na(py)) |>
    dplyr::inner_join(z, by = dplyr::join_by(file, px >= left, px <= right,
                                             py >= bottom, py <= top)) |>
    dplyr::arrange(.row, area) |>
    dplyr::distinct(.row, .keep_all = TRUE)
  samples |>
    dplyr::mutate(.row = dplyr::row_number()) |>
    dplyr::left_join(dplyr::select(hits, .row, hit_id, hit_name), by = ".row") |>
    dplyr::mutate(zone_id = hit_id, zone_name = hit_name) |>
    dplyr::select(-.row, -hit_id, -hit_name)
}

calibration_points <- function(d, x = NULL) {
  outcome_types <- c("calibration succeeded", "calibration failed - retrying",
                     "calibration failed - max failures")
  d <- d |>
    dplyr::mutate(attempt = 1L + cumsum(dplyr::lag(type %in% "calibration failed - retrying",
                                                   default = FALSE)),
                  .by = file)
  outcomes <- d |>
    dplyr::filter(type %in% outcome_types) |>
    dplyr::transmute(file, attempt, outcome = stringr::str_remove(type, "^calibration ")) |>
    dplyr::distinct(file, attempt, .keep_all = TRUE)
  p <- d |> dplyr::filter(type %in% "accuracy")
  num <- function(col) as_num(col_of(p, col))
  points <- tracking_keys(p, x) |>
    dplyr::mutate(attempt = p$attempt,
                  point_x = num("x_of_point_normalised"),
                  point_y = num("y_of_point_normalised"),
                  centroid_x = num("x_of_centroid_normalised"),
                  centroid_y = num("y_of_centroid_normalised"),
                  sd_x = num("sd_of_x_centroid_normalised"),
                  sd_y = num("sd_of_y_centroid_normalised"),
                  error = sqrt((centroid_x - point_x)^2 + (centroid_y - point_y)^2))
  bare <- d |>
    dplyr::distinct(file, .keep_all = TRUE) |>
    dplyr::select(-attempt) |>
    dplyr::inner_join(outcomes |> dplyr::anti_join(points, by = c("file", "attempt")),
                      by = "file")
  if (nrow(bare)) {
    points <- points |>
      dplyr::bind_rows(tracking_keys(bare, x) |> dplyr::mutate(attempt = bare$attempt))
  }
  points |>
    dplyr::left_join(outcomes, by = c("file", "attempt")) |>
    dplyr::relocate(attempt, outcome, .after = screen_id) |>
    dplyr::arrange(participant_private_id, file, attempt)
}

in_zone <- function(samples) {
  if (nrow(samples) == 0L) return("")
  paste0("; ", round(100 * mean(!is.na(samples$zone_id)), 1), "% in a zone")
}

#' @export
print.gorilla_eyetracking <- function(x, ...) {
  cat("<gorilla_eyetracking>\n")
  if (!is.null(x$gaze)) {
    cat(plural(nrow(x$gaze), "gaze sample"), " from ",
        plural(dplyr::n_distinct(x$gaze$participant_private_id), "participant"), " in ",
        plural(dplyr::n_distinct(x$gaze$file), "recording"), in_zone(x$gaze), "\n", sep = "")
  }
  if (!is.null(x$calibration)) {
    attempts <- x$calibration |> dplyr::distinct(file, attempt, outcome)
    cat(plural(nrow(attempts), "calibration attempt"), " (",
        counts(table(dplyr::coalesce(attempts$outcome, "no outcome"))),
        ")\n", sep = "")
  }
  invisible(x)
}

#' @export
print.gorilla_mousetracking <- function(x, ...) {
  cat("<gorilla_mousetracking>\n")
  cat(plural(nrow(x$mouse), "sample"), " from ",
      plural(dplyr::n_distinct(x$mouse$participant_private_id), "participant"), " in ",
      plural(dplyr::n_distinct(x$mouse$file), "recording"), in_zone(x$mouse), "\n", sep = "")
  invisible(x)
}
