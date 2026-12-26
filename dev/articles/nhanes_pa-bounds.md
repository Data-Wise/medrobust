# Worked Example: A Misclassified Exposure (Physical Inactivity)

## The question

Is **inflammation** part of the link between **physical inactivity** and
**cardiovascular disease**? Activity is self-reported, and people with
heart disease may report it differently. That is *differential
misclassification of the exposure*. Inflammation is measured in the
laboratory (hs-CRP) and treated as correct.

We do not know how strongly reporting depends on disease. So we repeat
the analysis while allowing more and more dependence, and see when the
conclusion changes.

``` r

library(medrobust)
data("nhanes_pa")
```

| Variable | Meaning |
|----|----|
| `A_star` | less than 150 minutes of leisure-time activity a week, **by self-report** |
| `M` | hs-CRP of 3 mg/L or more |
| `Y` | ever told of coronary heart disease, angina, heart attack or stroke |
| `C1`, `C2`, `C3` | aged 50 or older, female, obese |

``` r

cells <- aggregate(A_star ~ M + Y + C1 + C2 + C3, nhanes_pa,
                   function(a) c(n = length(a), inactive = sum(a)))
head(cells[order(cells$A_star[, "n"]), ], 3)  # smallest cells
```

       M Y C1 C2 C3 A_star.n A_star.inactive
    12 1 1  0  1  0        6               5
    4  1 1  0  0  0        7               6
    27 0 1  0  1  1        9               6

## The sensitivity region

We assume sensitivity and specificity of 0.80 to 0.95 among people
without the disease. These values are an assumption for illustration,
not taken from a validation study. The first region has no dependence on
disease (`psi_sn` = 1). In the next two, people with the disease report
inactivity more accurately, with `psi_sn` up to 2 and 3. The last also
allows the opposite, down to 1/3. Specificity does not depend on disease
in any of them; that is another assumption.

## The bounds

For each region we combine the default search with one that covers the
edges:

``` r

set.seed(2026)  # for the resampling behind the confidence intervals
confounders <- c("C1", "C2", "C3")
fits <- lapply(list(c(1, 1), c(1, 2), c(1, 3), c(1 / 3, 3)), function(psi) {
  run <- function(...) {
    bound_ne(
      data = nhanes_pa, exposure = "A_star", mediator = "M", outcome = "Y",
      confounders = confounders, misclassified_variable = "exposure",
      sensitivity_region = sensitivity_region(
        sn0_range = c(0.80, 0.95), sp0_range = c(0.80, 0.95),
        psi_sn_range = psi, psi_sp_range = c(1, 1)
      ),
      verbose = FALSE, ...
    )
  }
  list(psi = psi, default = run(ci_method = "analytic"),
       edges = run(grid_method = "regular", n_grid = 10))
})

bounds <- do.call(rbind, lapply(fits, function(f) {
  data.frame(
    psi_sn = paste(round(f$psi, 2), collapse = " to "),
    NDE_lower = min(f$default@NDE_lower, f$edges@NDE_lower),
    NDE_upper = max(f$default@NDE_upper, f$edges@NDE_upper),
    NIE_lower = min(f$default@NIE_lower, f$edges@NIE_lower),
    NIE_upper = max(f$default@NIE_upper, f$edges@NIE_upper),
    falsified = f$default@falsified_proportion
  )
}))
# Each region contains the one before, so its limits are at least as wide
for (v in c("NDE_lower", "NIE_lower")) bounds[[v]] <- cummin(bounds[[v]])
for (v in c("NDE_upper", "NIE_upper")) bounds[[v]] <- cummax(bounds[[v]])

naive <- fits[[1]]$default@naive_estimates
data.frame(bounds[1], round(bounds[-1], 3))
```

         psi_sn NDE_lower NDE_upper NIE_lower NIE_upper falsified
    1    1 to 1     1.673     1.935     1.015     1.018     0.728
    2    1 to 2     1.001     1.935     1.015     1.023     0.482
    3    1 to 3     0.823     1.935     1.015     1.023     0.385
    4 0.33 to 3     0.823     2.322     1.015     1.023     0.513

``` r

round(c(naive_NDE = naive$nde, naive_NIE = naive$nie), 3)
```

    naive_NDE naive_NIE
        1.577     1.011 

All effects are odds ratios. `falsified` is the share of parameter sets
the data contradict.

**One very small cell drives that share:**

``` r

cells$share <- cells$A_star[, "inactive"] / cells$A_star[, "n"]
head(cells[order(-cells$share), ], 2)  # highest shares reporting inactivity
```

       M Y C1 C2 C3 A_star.n A_star.inactive     share
    3  0 1  0  0  0       11              10 0.9090909
    16 1 1  1  1  0       60              54 0.9000000

Of the 11 people with the disease who are under 50, male, not obese and
have low hs-CRP, 10 report inactivity. That rate, 0.91, cannot exceed
the sensitivity, so without dependence on disease every sensitivity
below 0.91 is ruled out. The check ignores sampling error, and one
person more or less would change it. The bounds may therefore be too
narrow, most of all in the first region.

``` r

sensitivity_plot(fits[[4]]$default, param = "psi_sn", effect = "NDE")
```

![Bounds of the direct effect along psi_sn. Below 1 the band runs from
1.72 to 2.32. It falls as psi_sn grows, to about 0.82 to 1.42 at 3, and
its lower limit reaches 1 near 2. The naive estimate, 1.58, lies below
the band for psi_sn under 1 and above it from about
1.5.](nhanes_pa-bounds_files/figure-html/fig-sensitivity-1.png)

Figure 1: Direct effect for psi_sn from 1/3 to 3 (default search)

## Can we trust the confidence intervals?

Here we cannot. They rest on resampled data, and most resamples
contradict the parameter sets that give the bounds:

``` r

used <- do.call(rbind, lapply(fits, function(f) {
  ci <- f$default@analytic_ci
  data.frame(
    psi_sn = paste(round(f$psi, 2), collapse = " to "),
    NDE_lower = ci$NDE[["n_used_lower"]], NDE_upper = ci$NDE[["n_used_upper"]],
    NIE_lower = ci$NIE[["n_used_lower"]], NIE_upper = ci$NIE[["n_used_upper"]]
  )
}))
used  # resamples used, of 200
```

         psi_sn NDE_lower NDE_upper NIE_lower NIE_upper
    1    1 to 1        26        11        42         9
    2    1 to 2         6        14        32         3
    3    1 to 3        24         9        32         7
    4 0.33 to 3        11        13        45         9

At most 45 of 200 were usable, and in one case only 3. Intervals from so
few resamples are probably too narrow and change with the seed, so we do
not report them. The bounds say what misclassification can do; how much
chance adds is not settled by this analysis.

## Reading the result

**If reporting does not depend on disease**, the bounds for the direct
effect lie *above* the naive estimate of 1.58: here ignoring the
misclassification makes the association look too small.

**As the dependence grows, the direct effect becomes uncertain.** Its
lower limit falls from 1.67 to 1.00 when the odds of reporting
inactivity correctly may be twice as high in people with the disease,
and to 0.82 when they may be three times as high. At that point a higher
rate of reported inactivity among people with heart disease could be a
matter of reporting alone.

**If people with the disease report inactivity less accurately**, the
direct effect could also be larger than any of this suggests: the upper
limit rises to 2.32.

**The indirect effect is very small in all four regions**: between 1.015
and 1.023. Misclassification of this kind barely moves it.

## What the bounds do not cover

- **Time order.** Everything was measured at one time. Heart disease can
  cause inactivity and raise hs-CRP, so these are associations, not
  effects of inactivity.
- **Confounding.** We adjust for three yes/no variables only. Obesity
  may also be a result of inactivity.
- **Survey design.** The analysis does not use the NHANES weights, so it
  describes this sample, not the United States population.
- **Other error.** The disease is also self-reported, and the method
  assumes it is correct.

The data are all complete cases from NHANES 2015 to 2018;
`system.file("scripts", "prepare_nhanes_pa.R", package = "medrobust")`
shows how they were made.

## References

- Centers for Disease Control and Prevention. *National Health and
  Nutrition Examination Survey*, 2015–2016 and 2017–2018.
  <https://www.cdc.gov/nchs/nhanes/>
- Imbens, G. W., & Manski, C. F. (2004). Confidence intervals for
  partially identified parameters. *Econometrica*, 72(6), 1845–1857.
  <https://doi.org/10.1111/j.1468-0262.2004.00555.x>
