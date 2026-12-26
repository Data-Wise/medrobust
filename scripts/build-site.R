# Build the website for one destination: Rscript scripts/build-site.R {root|dev}
#
#   root: the released version, in docs/. Refuses a development version.
#   dev:  the development version, in docs/dev/, with a banner on every page.
#
# Used by .github/workflows/pkgdown.yaml. pkgdown finds no articles below a hidden
# folder, so run it in a copy when the checkout is in one.

released <- "https://data-wise.github.io/medrobust/"

site_override <- function(destination, version) {
  if (destination == "root") {
    parts <- unclass(package_version(version))[[1]]
    if (length(parts) != 3 || parts[3] >= 9000) {
      stop("the root site needs a release version, not ", version, call. = FALSE)
    }
    return(list(development = list(mode = "release")))
  }
  banner <- paste0(
    '<div class="medrobust-dev-banner">This is the documentation of the development version (',
    version, '). The released version is at <a href="', released,
    '">data-wise.github.io/medrobust</a>.</div>'
  )
  # Source links open the dev branch, not the default branch
  list(development = list(mode = "devel"),
       repo = list(branch = "dev"),
       template = list(includes = list(before_body = banner)))
}

# pkgdown 2.2.1 does not pass a Quarto article's `description:` to the page head.
article_description <- function(qmd) {
  x <- readLines(qmd, warn = FALSE, encoding = "UTF-8")
  end <- which(x == "---")[2]
  yaml::yaml.load(paste(x[2:(end - 1)], collapse = "\n"))$description
}

add_article_description <- function(html, description) {
  if (is.null(description)) stop(basename(html), " has no description", call. = FALSE)
  x <- readLines(html, warn = FALSE, encoding = "UTF-8")
  at <- grep("</title>", x, fixed = TRUE)[1]
  if (is.na(at)) stop(html, " has no <title>", call. = FALSE)
  text <- htmltools::htmlEscape(description, attribute = TRUE)
  x <- x[!grepl('<meta (name="description"|property="og:description")', x)]
  meta <- c(sprintf('<meta name="description" content="%s">', text),
            sprintf('<meta property="og:description" content="%s">', text))
  writeLines(append(x, meta, after = at), html, useBytes = TRUE)
}

# pkgdown writes alt='' for every example plot. In the order of the plots on the page.
example_alt <- list(
  bound_ne = c(
    "Bounds on the indirect and direct effects along the sensitivity odds ratio, with the naive estimates"
  ),
  falsification_summary = c(
    "Share of evaluated parameter sets that were falsified: overall, by parameter, and by pairs of parameter values"
  ),
  sensitivity_plot = c(
    "Bounds on the indirect effect along the sensitivity odds ratio, drawn as a stepped band",
    "Bounds on the indirect and direct effects along the sensitivity odds ratio, as two bands",
    "The same plot with a custom title and the legend position changed"
  )
)

add_example_alt <- function(html, alt) {
  x <- paste(readLines(html, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  empty <- gregexpr("(?<=class=\"r-plt img\"><img )src=\"[^\"]*\" alt=\"\"", x, perl = TRUE)
  found <- regmatches(x, empty)[[1]]
  if (length(found) != length(alt)) {
    stop(basename(html), " has ", length(found), " example plots, not ", length(alt),
         "; update example_alt in scripts/build-site.R", call. = FALSE)
  }
  regmatches(x, empty) <- list(mapply(
    function(img, text) sub('alt=""', paste0('alt="', text, '"'), img, fixed = TRUE), found, alt
  ))
  writeLines(x, html, useBytes = TRUE)
}

build_site <- function(destination) {
  version <- read.dcf("DESCRIPTION", "Version")[[1]]
  pkg <- pkgdown::as_pkgdown(".", override = site_override(destination, version))
  pkgdown::build_site_github_pages(pkg, new_process = FALSE, install = FALSE)

  site <- if (destination == "dev") "docs/dev" else "docs"
  other <- if (destination == "dev") "docs/index.html" else "docs/dev"
  if (!file.exists(file.path(site, "index.html")) || file.exists(other)) {
    stop("the ", destination, " site was not built in ", site, " alone", call. = FALSE)
  }
  for (qmd in list.files("vignettes/articles", "[.]qmd$", full.names = TRUE)) {
    html <- file.path(site, "articles", sub("[.]qmd$", ".html", basename(qmd)))
    add_article_description(html, article_description(qmd))
  }
  for (topic in names(example_alt)) {
    add_example_alt(file.path(site, "reference", paste0(topic, ".html")), example_alt[[topic]])
  }
}

if (sys.nframe() == 0L) {
  destination <- commandArgs(trailingOnly = TRUE)
  if (!identical(destination, "root") && !identical(destination, "dev")) {
    stop("usage: Rscript scripts/build-site.R {root|dev}", call. = FALSE)
  }
  build_site(destination)
}
