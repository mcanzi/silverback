#' Replace participant identifiers
#'
#' Replaces the public identifiers that can link participants to a
#' recruitment platform, such as Prolific or SONA IDs, with codes such as
#' `P001`.
#' The same participant gets the same code in all tables. The private
#' identifiers assigned by 'Gorilla' are kept, because they do not identify
#' anyone outside 'Gorilla'. Answers that participants typed in, such as an
#' ID entered in a questionnaire, and values saved to the store are not
#' changed. A store column can be named in `columns`.
#'
#' The codes follow the private identifiers, so someone who took part twice
#' gets two codes. Run [gorilla_checks()] first, because its `duplicate` check
#' needs the original public IDs.
#'
#' @param x A `gorilla_data` object from [read_gorilla()].
#' @param columns Columns to replace. By default the public ID, the external
#'   session ID and the completion code. A name that is not a column of the
#'   data gives an error.
#'
#' @return `x` with the identifiers replaced. Participants without a value
#'   keep `NA`.
#'
#' @examples
#' g <- read_gorilla(gorilla_example())
#' gorilla_participants(blind_ids(g))
#' @export
blind_ids <- function(x, columns = c("participant_public_id",
                                     "participant_external_session_id",
                                     "participant_completion_code")) {
  check_gorilla(x)
  check_names(columns, "columns")
  unknown <- setdiff(columns, c(id_cols, names(x$participants), names(x$tasks)))
  if (length(unknown)) {
    stop("Unknown column: ", paste(unknown, collapse = ", "), call. = FALSE)
  }
  ids <- x$participants$participant_private_id
  code <- sprintf(paste0("P%0", max(3L, nchar(length(ids))), "d"), seq_along(ids))
  for (part in c("participants", "tasks", "questionnaires")) {
    if (is.null(x[[part]])) next
    new <- code[match(x[[part]]$participant_private_id, ids)]
    replaced <- intersect(columns, names(x[[part]]))
    x[[part]][replaced] <- purrr::map(x[[part]][replaced],
                                      \(v) dplyr::if_else(is.na(v), NA_character_, new))
  }
  x
}
