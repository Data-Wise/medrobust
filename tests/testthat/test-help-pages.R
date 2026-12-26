# The help pages describe the properties the objects have.

rd_db <- function() {
  source <- test_path("..", "..")
  if (dir.exists(file.path(source, "man"))) tools::Rd_db(dir = source) else tools::Rd_db("medrobust")
}

# Names of the \item{name}{text} entries in one section of a help page
rd_items <- function(rd, section) {
  parts <- rd[vapply(rd, function(x) identical(attr(x, "Rd_tag"), section), logical(1))][[1]]
  items <- parts[vapply(parts, function(x) identical(attr(x, "Rd_tag"), "\\item"), logical(1))]
  labels <- vapply(items, function(x) paste(unlist(x[[1]]), collapse = ""), character(1))
  trimws(unlist(strsplit(labels, ",")))
}

test_that("help pages list the properties of the returned objects", {
  db <- rd_db()
  skip_if(length(db) == 0, "no help pages found")
  classes <- list(
    bound_ne = medrobust_bounds, check_compatibility = compatibility_test,
    falsification_summary = .falsification_summary_class,
    simulate_dm_data = simulated_dm_data, power_analysis = power_analysis_result
  )
  for (page in names(classes)) {
    expect_setequal(rd_items(db[[paste0(page, ".Rd")]], "\\value"),
                    names(classes[[page]]@properties))
  }
  for (page in c("medrobust_bounds", "compatibility_test", "bootstrap_results")) {
    expect_setequal(rd_items(db[[paste0(page, ".Rd")]], "\\arguments"),
                    names(get(page)@properties))
  }
})

test_that("help pages contain no Markdown headings", {
  db <- rd_db()
  skip_if(length(db) == 0, "no help pages found")
  headings <- vapply(db, function(rd) any(grepl("(^|\n) *##", as.character(rd))), logical(1))
  # Comments in the code of examples and scripts are not headings
  expect_identical(names(db)[headings], character(0))
})
