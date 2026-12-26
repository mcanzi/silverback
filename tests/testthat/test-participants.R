test_that("participants hold status, randomiser and store values", {
  g <- example_data()
  p <- gorilla_participants(g)
  expect_equal(sum(p$participant_status == "complete"), 5L)
  expect_true(all(c("randomiser_ab12", "store_score", "start", "end", "minutes") %in% names(p)))
  expect_s3_class(p$start, "POSIXct")
  expect_true(all(p$end >= p$start))
  expect_equal(nrow(gorilla_participants(g, status = "complete")), 5L)
  expect_true(is.na(p$store_score[p$participant_status == "live"]))
})

test_that("the key of a repeat node is not an outcome of the participant", {
  dir <- new_dir()
  rows <- cbind(meta("201", "Task", "task-tm01", 2),
                `Repeat Key` = c("repeat-a1b2#1", "repeat-a1b2#2"), `switch-c3d4-switches` = "3")
  write_export(dir, "data_exp_55555-v1_task-tm01.csv", rows)
  p <- gorilla_participants(read_gorilla(dir))
  expect_false("repeat_key" %in% names(p))
  expect_equal(p$switch_c3d4_switches, 3L)
})

test_that("blind_ids replaces public identifiers consistently", {
  g <- example_data()
  b <- blind_ids(g)
  expect_true(all(grepl("^P[0-9]{3}$", b$participants$participant_public_id)))
  id <- b$participants$participant_private_id[2]
  code <- b$participants$participant_public_id[2]
  expect_true(all(b$tasks$participant_public_id[b$tasks$participant_private_id == id] == code))
  expect_false(any(b$tasks$participant_public_id %in% g$participants$participant_public_id))
})

test_that("blind_ids leaves no original identifier in the data or the written files", {
  dir <- example_copy()
  for (f in list.files(dir, "tasks|questionnaire", full.names = TRUE)) {
    d <- read_chr(f)
    known <- !is.na(d$`Participant Private ID`)
    d$`Participant Public ID`[known] <- paste0("pub", d$`Participant Private ID`[known])
    d$`Participant External Session ID`[known] <- paste0("ses", d$`Participant Private ID`[known])
    d$`Participant Completion Code`[known] <- paste0("fin", d$`Participant Private ID`[known])
    readr::write_csv(d, f, na = "")
  }
  g <- read_gorilla(dir, quiet = TRUE)
  original <- "(pub|ses|fin)[0-9]"
  expect_match(deparse(g), original, all = FALSE)
  b <- blind_ids(g)
  expect_no_match(deparse(b), original)
  expect_no_match(unlist(lapply(write_gorilla(b, new_dir()), readLines)), original)
  expect_equal(blind_ids(b), b)
})

test_that("columns added by the user do not stand in for arguments", {
  g <- example_data()
  g$participants$status <- "x"
  g$tasks[c("task", "new", "columns")] <- "x"
  g$questionnaires[c("task", "shared", "columns", "clean")] <- "x"
  expected <- example_data()
  expect_equal(nrow(gorilla_participants(g, status = "complete")), 5L)
  expect_equal(gorilla_trials(g, "Rhyme judgement"), gorilla_trials(expected, "Rhyme judgement"))
  expect_equal(gorilla_wide(g, "Background"), gorilla_wide(expected, "Background"))
  expect_equal(blind_ids(g)$tasks$participant_public_id,
               blind_ids(expected)$tasks$participant_public_id)
})
