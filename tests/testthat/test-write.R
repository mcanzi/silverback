test_that("write_gorilla writes one file per table", {
  g <- example_data()
  out <- file.path(new_dir(), "new", "csv")
  files <- write_gorilla(g, out)
  expect_equal(basename(files), c("participants.csv", "trials.csv", "questionnaires.csv",
                                  "questionnaires_long.csv"))
  trials <- readr::read_csv(files[2], show_col_types = FALSE)
  expect_equal(nrow(trials), nrow(gorilla_trials(g)))
  expect_equal(names(trials), names(gorilla_trials(g)))
  participants <- readr::read_csv(files[1], show_col_types = FALSE)
  expect_equal(nrow(participants), nrow(gorilla_participants(g)))
  wide <- readr::read_csv(files[3], show_col_types = FALSE)
  expect_equal(nrow(wide), nrow(gorilla_wide(g)))
  expect_false(any(grepl(",NA,", readLines(files[2]))))
})

test_that("write_gorilla can split trials by task and refuses to overwrite", {
  g <- example_data()
  out <- new_dir()
  write_gorilla(g, out)
  expect_error(write_gorilla(g, out), "exist already")
  files <- write_gorilla(g, out, by_task = TRUE, overwrite = TRUE)
  expect_true(all(c("trials_lexical_decision.csv", "trials_rhyme_judgement.csv") %in%
                    basename(files)))
  rhyme <- readr::read_csv(file.path(out, "trials_rhyme_judgement.csv"), show_col_types = FALSE)
  expect_false("spreadsheet_word" %in% names(rhyme))
})

test_that("write_gorilla skips tables the export does not have", {
  dir <- new_dir()
  file.copy(gorilla_example(tb1), dir)
  files <- write_gorilla(read_gorilla(dir, quiet = TRUE), file.path(dir, "out"))
  expect_equal(basename(files), c("participants.csv", "trials.csv"))
})

test_that("write_gorilla writes no trials by task when there are no responses", {
  g <- example_data()
  g$tasks <- g$tasks |> dplyr::filter(response_type %in% "continue")
  files <- write_gorilla(g, new_dir(), by_task = TRUE)
  expect_equal(basename(files), c("participants.csv", "questionnaires.csv",
                                  "questionnaires_long.csv"))
})

test_that("write_gorilla keeps the milliseconds of times", {
  dir <- new_dir()
  rows <- responses("101", c("a", "b", ""))
  rows$`UTC Timestamp` <- c("1767225601234", "1767225601999", "")
  write_export(dir, "data_exp_55555-v1_task-ab12.csv", rows)
  g <- read_gorilla(dir)
  files <- write_gorilla(g, file.path(dir, "out"))
  expect_equal(read_chr(files[2])$time,
               c("2026-01-01T00:00:01.234Z", "2026-01-01T00:00:01.999Z", NA))
  expect_equal(read_chr(files[1])$end, "2026-01-01T00:00:01.999Z")
})
