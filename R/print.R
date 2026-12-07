check_gorilla <- function(x) {
  if (!inherits(x, "gorilla_data")) {
    stop("`x` must be the output of `read_gorilla()`.", call. = FALSE)
  }
  invisible(x)
}

#' @export
print.gorilla_data <- function(x, ...) {
  f <- x$files |> dplyr::filter(rows > 0L)
  if (nrow(f) == 0L) {
    cat("<gorilla_data> no data (", plural(nrow(x$files), "empty file"), ")\n", sep = "")
    return(invisible(x))
  }
  versions <- f$version |> stringr::str_split(", ") |> unlist() |> unique()
  versions <- versions[order(as_num(versions), versions)]
  cat("<gorilla_data> experiment ", paste(unique(f$experiment), collapse = ", "),
      ", version", if (length(versions) > 1L) "s", " ", paste(versions, collapse = ", "),
      "\n", plural(NROW(x$participants), "participant"), "\n", sep = "")
  if (any(!is.na(x$participants$participant_status))) {
    status <- x$participants |>
      dplyr::filter(!is.na(participant_status)) |>
      dplyr::count(participant_status)
    cat("  ", paste(status$participant_status, status$n, sep = ": ", collapse = ", "), "\n",
        sep = "")
  }
  if (NROW(x$tasks) > 0L) {
    labels <- c(task_builder_1 = "Task Builder 1", task_builder_2 = "Task Builder 2",
                task_unknown = "unknown builder")
    tasks <- x$tasks |>
      dplyr::filter(!is.na(task_name)) |>
      dplyr::summarise(builder = paste(labels[unique(builder)], collapse = ", "),
                       n = dplyr::n_distinct(participant_private_id), .by = task_name) |>
      dplyr::arrange(task_name)
    cat("Tasks:\n", paste0("  ", tasks$task_name, " (", tasks$builder, "): ",
                           purrr::map_chr(tasks$n, \(n) plural(n, "participant")), "\n"),
        sep = "")
  }
  if (NROW(x$questionnaires) > 0L) {
    quest <- x$questionnaires |>
      dplyr::summarise(items = dplyr::n_distinct(item),
                       n = dplyr::n_distinct(participant_private_id), .by = task_name) |>
      dplyr::arrange(task_name)
    cat("Questionnaires:\n", paste0("  ", quest$task_name, ": ",
                                    purrr::map_chr(quest$items, \(n) plural(n, "item")), ", ",
                                    purrr::map_chr(quest$n, \(n) plural(n, "participant")),
                                    "\n"), sep = "")
  }
  skipped <- sum(x$files$rows == 0L)
  if (skipped) cat(plural(skipped, "empty file"), " skipped\n", sep = "")
  invisible(x)
}
