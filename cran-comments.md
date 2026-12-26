## Submission summary

This is a new submission of **medrobust** (version 0.5.0). The package has not
previously been on CRAN.

medrobust provides partial-identification sensitivity analysis for causal mediation
effects (Natural Direct and Indirect Effects) when the exposure or mediator is subject to
*differential* misclassification. It derives bounds that remain valid without validation
data or gold-standard measurements. The package has no dependencies outside CRAN.

## Test environments

Version 0.5.0 still needs the checks below before submission. The results for 0.4.4 do not
apply to it.

* Local, on the tarball built from the `v0.5.0` tag: `R CMD check --as-cran --run-donttest`: not run yet
* win-builder R-devel, R-release and R-oldrelease: not run yet
* r-hub: not run yet
* GitHub Actions (macOS, Ubuntu and Windows, R release): run on every pull request

## R CMD check results

To be filled in from the runs above. For 0.4.4 the only NOTE was the new submission. On
win-builder it also listed "possibly misspelled words" in DESCRIPTION: *BCa*, *Imbens*, *Manski*,
*NDE*, *NIE* and *Tofighi*. All are spelled correctly: *Imbens*, *Manski* and *Tofighi* are author
surnames, *BCa* is the bias-corrected and accelerated bootstrap, and *NDE*/*NIE* are the natural
direct/indirect effects, spelled out in the Description.

```
* checking CRAN incoming feasibility ... NOTE
  Maintainer: 'Davood Tofighi <dtofighi@gmail.com>'
  New submission
```

## Notes for the CRAN team

* **No vignettes in the built package.** All documentation articles (`.qmd` Quarto
  files) are placed in `vignettes/articles/`, which is listed in `.Rbuildignore`. They
  are served only on the pkgdown site (`https://data-wise.github.io/medrobust/`). There
  is no `VignetteBuilder` entry in `DESCRIPTION`, so `R CMD check` does not attempt to
  build any vignettes and the `checking re-building of vignette outputs` step is skipped.
* The `Description` explains all acronyms and gives method references in the requested
  `authors (year) <doi:...>` / `<ISBN:...>` form.
* All exported objects document their return value via `\value`. Examples use
  `\donttest{}` and execute against small simulated data. None uses `\dontrun{}`.

## Downstream dependencies

This is a new submission, so there are no reverse dependencies to check.
