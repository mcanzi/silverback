findings <- function(check, detail, participant_private_id = NA_character_,
                     task_name = NA_character_) {
  tibble::tibble(check = check, participant_private_id = as.character(participant_private_id),
                 task_name = as.character(task_name), detail = detail)
}

#' Check Gorilla data for common problems
#'
#' Lists participants and tasks that may need a closer look before the
#' analysis. Each row describes one finding. The function removes nothing,
#' so you decide what to exclude.
#'
#' The checks are
#' \describe{
#'   \item{status}{Participants whose status is not `complete`, such as live
#'     or rejected participants included by hand. Skipped if the export has
#'     no status column.}
#'   \item{versions}{Data from more than one version of the experiment.}
#'   \item{duplicate}{The same public ID under several private IDs, which
#'     usually means that someone took part more than once.}
#'   \item{missing_task}{Participants who did not do a task that most
#'     participants with the same outcomes of randomiser, branch, order,
#'     counterbalance and allocator nodes did.}
#'   \item{unbalanced}{Randomiser nodes whose groups differ in size by more
#'     than the ratio `balance`.}
#'   \item{device}{Participants who used a different type of device from
#'     most participants.}
#'   \item{fast}{Participants with more than the proportion `max_fast` of
#'     responses in a task faster than `fast` milliseconds.}
#'   \item{same_response}{Participants who gave the same response in more
#'     than the proportion `max_same` of at least `min_responses` responses in
#'     a task where other responses were possible. For components that
#'     recorded no response values, the object clicked or chosen counts as the
#'     response.}
#' }
#'
#' @param x A `gorilla_data` object from [read_gorilla()].
#' @param fast Reaction time in milliseconds below which a response counts
#'   as fast.
#' @param max_fast Largest acceptable proportion of fast responses.
#' @param max_same Largest acceptable proportion of identical responses.
#' @param min_responses Fewest responses in a task for the `same_response`
#'   check to apply.
#' @param balance Largest acceptable ratio between the largest and the
#'   smallest group of a randomiser node.
#'
#' @return A tibble with columns `check`, `participant_private_id`,
#'   `task_name` and `detail`, with no rows if nothing was found.
#'
#' @seealso [summary.gorilla_data()] for an overview of each task.
#'
#' @examples
#' g <- read_gorilla(gorilla_example(), quiet = TRUE)
#' gorilla_checks(g)
#' @export
gorilla_checks <- function(x, fast = 200, max_fast = 0.1, max_same = 0.9,
                           min_responses = 10, balance = 1.5) {
  check_gorilla(x)
  check_number(fast, "fast", min = 0)
  check_number(max_fast, "max_fast", min = 0, max = 1)
  check_number(max_same, "max_same", min = 0, max = 1)
  check_number(min_responses, "min_responses", min = 0)
  check_number(balance, "balance", min = 1)
  p <- x$participants
  dplyr::bind_rows(
    findings(character(), character()),
    if (!is.null(p)) participant_findings(p, balance),
    if (!is.null(p) && !is.null(x$tasks)) missing_task_findings(p, x$tasks),
    if (!is.null(x$tasks)) response_findings(x, fast, max_fast, max_same, min_responses)
  )
}

participant_findings <- function(p, balance) {
  incomplete <- p |>
    dplyr::filter(any(!is.na(participant_status)), !participant_status %in% "complete")
  versions <- table(col_of(p, "experiment_version"))
  shared <- p |>
    dplyr::mutate(public = as.character(col_of(p, "participant_public_id"))) |>
    dplyr::filter(!is.na(public), !toupper(public) %in% c("BLIND", "BLINDED")) |>
    dplyr::mutate(n = dplyr::n(), ids = paste(participant_private_id, collapse = ", "),
                  .by = public) |>
    dplyr::filter(n > 1L)
  type <- as.character(col_of(p, "participant_device_type"))
  main <- names(sort(table(type), decreasing = TRUE))[1L]
  odd <- which(type != main)
  groups <- names(p) |>
    stringr::str_subset("^randomiser_") |>
    purrr::set_names() |>
    purrr::map(\(node) table(p[[node]])) |>
    purrr::keep(\(n) length(n) > 1L && max(n) / min(n) > balance)
  dplyr::bind_rows(
    findings("status", paste0("status is ", incomplete$participant_status, recycle0 = TRUE),
             incomplete$participant_private_id),
    if (length(versions) > 1L) {
      findings("versions", paste("participants by experiment version:", counts(versions)))
    },
    findings("duplicate", paste0("public ID shared by private IDs ", shared$ids, recycle0 = TRUE),
             shared$participant_private_id),
    findings("unbalanced", paste0(sub("_", "-", names(groups)), " groups: ",
                                  purrr::map_chr(groups, counts), recycle0 = TRUE)),
    findings("device", paste0("device type ", type[odd], "; most participants used ", main,
                              recycle0 = TRUE), p$participant_private_id[odd])
  )
}

missing_task_findings <- function(p, tasks) {
  nodes <- stringr::str_subset(names(p), "^(randomiser|branch|order|counterbalance|allocator)_")
  groups <- tibble::tibble(participant_private_id = p$participant_private_id,
                           signature = do.call(paste, c("", p[nodes], sep = "|"))) |>
    dplyr::mutate(size = dplyr::n(), .by = signature)
  done <- tasks |>
    dplyr::filter(!is.na(task_name)) |>
    dplyr::distinct(participant_private_id, task_name)
  expected <- groups |>
    dplyr::inner_join(done, by = "participant_private_id") |>
    dplyr::count(signature, size, task_name, name = "did") |>
    dplyr::filter(size >= 2L, did > size / 2)
  missing <- groups |>
    dplyr::inner_join(expected, by = c("signature", "size"), relationship = "many-to-many") |>
    dplyr::anti_join(done, by = c("participant_private_id", "task_name"))
  findings("missing_task",
           paste0("not done, although ", missing$did, " of ", missing$size,
                  " participants with the same node outcomes did it", recycle0 = TRUE),
           missing$participant_private_id, missing$task_name)
}

response_findings <- function(x, fast, max_fast, max_same, min_responses) {
  tr <- gorilla_trials(x, quiet = TRUE)
  no_value <- empty_responses(tr) |> dplyr::mutate(no_value = TRUE)
  tr <- tr |>
    dplyr::left_join(no_value, by = c("task_name", "component")) |>
    dplyr::mutate(response = dplyr::if_else(no_value %in% TRUE, object, response))
  speed <- tr |>
    dplyr::summarise(timed = sum(!is.na(rt)),
                     quick = sum(rt < fast, na.rm = TRUE),
                     .by = c(participant_private_id, task_name)) |>
    dplyr::filter(timed > 0L, quick / timed > max_fast)
  same <- tr |>
    dplyr::filter(!is.na(response)) |>
    dplyr::mutate(options = dplyr::n_distinct(response), .by = task_name) |>
    dplyr::count(participant_private_id, task_name, options, response) |>
    dplyr::mutate(total = sum(n), .by = c(participant_private_id, task_name)) |>
    dplyr::slice_max(n, n = 1L, with_ties = FALSE, by = c(participant_private_id, task_name)) |>
    dplyr::filter(total >= min_responses, options > 1L, n / total > max_same)
  dplyr::bind_rows(
    findings("fast", sprintf("%.0f%% of %d timed responses faster than %g ms",
                             100 * speed$quick / speed$timed, speed$timed, fast),
             speed$participant_private_id, speed$task_name),
    findings("same_response", sprintf("response '%s' in %d of %d responses",
                                      same$response, same$n, same$total),
             same$participant_private_id, same$task_name)
  )
}
