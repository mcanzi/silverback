# Changelog

## silverback 0.2.1

- [`read_gorilla()`](https://mcanzi.de/silverback/reference/read_gorilla.md)
  reads combined files that have tasks from both task builders. Before,
  [`gorilla_trials()`](https://mcanzi.de/silverback/reference/gorilla_trials.md)
  left out the responses of the Task Builder 2 tasks.
- Questionnaires merged in the short format keep the answers given
  inside repeat nodes. Before, these columns were left out.
- [`gorilla_wide()`](https://mcanzi.de/silverback/reference/gorilla_wide.md)
  numbers repeated answers by the time they were given. Before, when a
  questionnaire was used twice in an experiment, the order followed the
  file names, so the later answer could be in the first column. The rows
  are sorted by participant.
- `x$questionnaires` has two new columns, `repeat_key` and `time`. A
  quantised value is joined to the answer of the same repetition.
- Files saved again from a spreadsheet program: reaction times,
  coordinates and other numbers that Gorilla records are read with
  decimal commas, timestamps that the program rounded give a warning,
  and empty rows and unnamed empty columns are ignored. Before, decimal
  commas gave missing values, and an unnamed column in a Task Builder 1
  file gave an error.
- A file in an encoding that is neither UTF-8, UTF-16 nor Windows-1252
  gives an error. Before, it could crash R.
- Codes such as `1.10` beside `1.1` and numbers of more than 15 digits
  stay text, because they would change as numbers.
- The warning about data read twice compares participants and nodes
  instead of file names, so combined files and files per node from
  different versions of an experiment no longer give it.
- Rows without a private ID are left out, with a warning if they hold
  data. A short format file with only the question texts counts as a
  file without data.
- [`gorilla_participants()`](https://mcanzi.de/silverback/reference/gorilla_participants.md)
  no longer has the column `repeat_key`.
- [`gorilla_trials()`](https://mcanzi.de/silverback/reference/gorilla_trials.md)
  keeps a column called `Name` in the spreadsheet of a Task Builder 2
  task.
- [`read_gorilla()`](https://mcanzi.de/silverback/reference/read_gorilla.md)
  reads Task Builder 1 files without spreadsheet columns.
- `write_gorilla(by_task = TRUE)` works when no task has a response.
- New hex logo: a photo of a silverback gorilla with its mouth open,
  among leaves.

## silverback 0.2.0

- The example export includes eye tracking and mouse tracking
  recordings, so the examples of
  [`read_eyetracking()`](https://mcanzi.de/silverback/reference/read_eyetracking.md)
  and
  [`read_mousetracking()`](https://mcanzi.de/silverback/reference/read_mousetracking.md)
  run.
- [`read_eyetracking()`](https://mcanzi.de/silverback/reference/read_eyetracking.md)
  and
  [`read_mousetracking()`](https://mcanzi.de/silverback/reference/read_mousetracking.md)
  read recordings saved as Windows-1252 or UTF-16, with a warning for
  Windows-1252, instead of failing with an unclear error.
- [`read_gorilla()`](https://mcanzi.de/silverback/reference/read_gorilla.md)
  warns about rows that are exact copies of another row in the same
  file, and a damaged ZIP archive gives a plain error.
- Printing a `gorilla_data` object uses the singular for tasks and
  questionnaires with one participant or item.
- [`read_eyetracking()`](https://mcanzi.de/silverback/reference/read_eyetracking.md)
  and
  [`read_mousetracking()`](https://mcanzi.de/silverback/reference/read_mousetracking.md)
  read a recording that is in `path` more than once, as after copying a
  download, only once and with a warning. Before, its samples were in
  the tables twice. A name in `zones` that no zone has gives a warning.
- [`read_gorilla()`](https://mcanzi.de/silverback/reference/read_gorilla.md)
  says that the same events appear in more than one file when a download
  was copied into a second folder. Before, the warning said that the
  files were read both as CSV and as Excel.
- [`read_gorilla()`](https://mcanzi.de/silverback/reference/read_gorilla.md)
  reads large files faster.
- [`blind_ids()`](https://mcanzi.de/silverback/reference/blind_ids.md)
  gives an error for a column that does not exist, instead of leaving
  the identifiers as they are, and replaces `participant_private_id` in
  the questionnaires too if it is one of the `columns`.
- [`gorilla_participants()`](https://mcanzi.de/silverback/reference/gorilla_participants.md)
  gives an error when the data contain no participants, like
  [`gorilla_trials()`](https://mcanzi.de/silverback/reference/gorilla_trials.md)
  and
  [`gorilla_wide()`](https://mcanzi.de/silverback/reference/gorilla_wide.md)
  for tasks and questionnaires.
- [`summary()`](https://rdrr.io/r/base/summary.html) gives `NA` instead
  of `NaN` for tasks without reaction times or scores, and no longer
  warns about tasks without responses. Printing recordings without
  samples or tables filtered to no rows leaves out the empty parts.
- The `fast` check of
  [`gorilla_checks()`](https://mcanzi.de/silverback/reference/gorilla_checks.md)
  gives the number of responses with a reaction time, which its
  percentage is based on, instead of all responses.

## silverback 0.1.0

- silverback can be installed from R-universe
  (<https://mcanzi.r-universe.dev>).
- [`read_gorilla()`](https://mcanzi.de/silverback/reference/read_gorilla.md)
  reads exports from Task Builder 1 and 2 and Questionnaire Builder 1
  and 2, in long and short format, downloaded as one file per node or as
  combined files, from folders, single files or ZIP archives. Codes such
  as `007` and keys such as `T` stay text.
- [`gorilla_trials()`](https://mcanzi.de/silverback/reference/gorilla_trials.md)
  returns one row per response with the same columns for both task
  builders, including the repeat key, the task version and the timing
  columns of the export.
- [`gorilla_wide()`](https://mcanzi.de/silverback/reference/gorilla_wide.md)
  returns questionnaire answers with one row per participant.
- [`gorilla_participants()`](https://mcanzi.de/silverback/reference/gorilla_participants.md)
  collects status, device, timing, randomiser, branch and checkpoint
  outcomes and store values per participant.
- [`summary()`](https://rdrr.io/r/base/summary.html) describes each task
  and questionnaire, and
  [`gorilla_checks()`](https://mcanzi.de/silverback/reference/gorilla_checks.md)
  lists incomplete participants, repeated participation, missing tasks,
  fast or identical responses, unusual devices and unbalanced
  randomisers.
- [`blind_ids()`](https://mcanzi.de/silverback/reference/blind_ids.md)
  replaces public participant identifiers.
- [`write_gorilla()`](https://mcanzi.de/silverback/reference/write_gorilla.md)
  writes the tidy tables to CSV files.
- [`read_gorilla()`](https://mcanzi.de/silverback/reference/read_gorilla.md)
  no longer warns about parsing issues when the `END OF FILE` row has no
  trailing commas, as in recent exports. Other rows with the wrong
  number of columns give one warning that names the file.
- [`read_gorilla()`](https://mcanzi.de/silverback/reference/read_gorilla.md)
  reads files saved with tabs as separators, also when a question text
  in the header contains commas or line breaks, and no longer treats the
  `UTC Date` and `Local Date` columns of older exports as spreadsheet
  columns.
- Objects of Questionnaire Builder 2 that share a name within a
  questionnaire, such as several objects left as `Rating Scale`, are now
  kept apart by their object ID instead of being treated as repeated
  answers.
- [`read_eyetracking()`](https://mcanzi.de/silverback/reference/read_eyetracking.md)
  and
  [`read_mousetracking()`](https://mcanzi.de/silverback/reference/read_mousetracking.md)
  read the recordings of the Eye Tracking (Webgazer) and Mouse Tracking
  components of Task Builder 2: gaze and mouse samples assigned to
  screen zones, the zones themselves, and the accuracy and outcome of
  each calibration attempt.
- [`gorilla_trials()`](https://mcanzi.de/silverback/reference/gorilla_trials.md)
  gives a message when a component, such as a Click Response without
  response values, recorded empty responses, and
  [`gorilla_checks()`](https://mcanzi.de/silverback/reference/gorilla_checks.md)
  then uses the clicked object for the `same_response` check. The
  `response` column itself is not changed.
- [`read_gorilla()`](https://mcanzi.de/silverback/reference/read_gorilla.md)
  reads Excel downloads (`.xlsx`) and gives the same tables as for CSV
  downloads. It warns when the same file is read in both formats.
- [`read_gorilla()`](https://mcanzi.de/silverback/reference/read_gorilla.md)
  reads CSV files saved in Windows-1252 (with a warning) or UTF-16,
  skips empty 0-byte files, and warns when the same events appear in
  more than one file, as after downloading or copying a file twice, or
  when a column name appears twice in a file. A file that is not text
  gives a plain error.
- Exports without the status, task name or timestamp columns no longer
  stop [`print()`](https://rdrr.io/r/base/print.html),
  [`summary()`](https://rdrr.io/r/base/summary.html),
  [`gorilla_checks()`](https://mcanzi.de/silverback/reference/gorilla_checks.md)
  or
  [`write_gorilla()`](https://mcanzi.de/silverback/reference/write_gorilla.md),
  and `write_gorilla(by_task = TRUE)` keeps trials without a task name
  in `trials_unknown_task.csv`. Writing data without any rows writes
  nothing.
- Arguments of the wrong type give clear errors in all functions.
