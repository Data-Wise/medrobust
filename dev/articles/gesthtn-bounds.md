# Worked Example: A Misclassified Mediator (Gestational Hypertension)

## The question

Older mothers have more preterm births. How much of that goes through
**gestational hypertension**? The birth certificate records it poorly:
many true cases are missing. Recording may also depend on the outcome,
because preterm deliveries are looked at more closely. That is
*differential misclassification of the mediator*.

There are no validation data for these births. So instead of one
corrected estimate we compute the range of effects that fits the data
for all plausible error rates. Hochstedler Webb and Wells (2025) studied
the same question with a method that gives a single estimate under
further assumptions.

``` r

library(medrobust)
data("gesthtn")
```

| Variable | Meaning                                  |
|----------|------------------------------------------|
| `A`      | mother aged 35 or older                  |
| `M_star` | gestational hypertension **as recorded** |
| `Y`      | preterm birth (before 37 weeks)          |
| `C1`     | any earlier live birth                   |

The cells are combinations of `A` and `C1`. The method also uses the
outcome groups within them, so look at those too:

``` r

ftable(xtabs(~ A + C1 + Y, gesthtn))
```

         Y    0    1
    A C1
    0 0    1507  158
      1    2006  298
    1 0     205   35
      1     671  120

The smallest group has only 35 births: older mothers with a first,
preterm birth.

## The sensitivity region

Dietz et al. (2015) compared birth certificates with medical records at
two sites. For this item they found sensitivity of 33.5% (corrected in
an erratum) and 62.5%, and specificity above 90%. Our region covers both
estimates. We add that preterm deliveries are recorded at least as well
as term ones:

``` r

region <- sensitivity_region(
  sn0_range    = c(0.30, 0.70),
  sp0_range    = c(0.90, 0.99),
  psi_sn_range = c(1, 3),   # recorded as well, or better, for preterm births
  psi_sp_range = c(1, 1)    # false positives do not depend on the outcome
)
```

## The bounds

``` r

set.seed(2026)  # for the resampling behind the confidence intervals
b <- bound_ne(
  data = gesthtn, exposure = "A", mediator = "M_star", outcome = "Y",
  confounders = "C1", misclassified_variable = "mediator",
  sensitivity_region = region, ci_method = "analytic", verbose = FALSE
)
```

``` r

data.frame(
  naive = c(b@naive_estimates$nde, b@naive_estimates$nie),
  lower = c(b@NDE_lower, b@NIE_lower),
  upper = c(b@NDE_upper, b@NIE_upper),
  row.names = c("NDE", "NIE")
) |> round(2)
```

        naive lower upper
    NDE  1.24  0.85  1.29
    NIE  1.04  1.03  1.58

The naive column ignores the misclassification. All values are odds
ratios.

``` r

plot(b)
```

![Bounds plot on the odds ratio scale. The direct effect bar runs from
0.85 to 1.29, across 1, with the naive estimate, 1.24, near its upper
end. The indirect effect bar runs from 1.03 to 1.58, above 1, with the
naive estimate, 1.04, near its lower
end.](gesthtn-bounds_files/figure-html/fig-bounds-1.png)

Figure 1: Bounds, with the naive estimates (diamonds)

### What the data rule out

``` r

b@data_limits
```

      parameter outcome lower_limit          cell
    1       sn0       0   0.1028534 A = 0, C1 = 0
    2       sn1       1   0.2857143 A = 1, C1 = 0
    3       sp0       0   0.9386839 A = 0, C1 = 1
    4       sp1       1   0.8657718 A = 0, C1 = 1

``` r

round(b@falsified_proportion, 2)  # share of an even sample of the region
```

    [1] 0.43

`b@data_limits` shows the lowest sensitivity and specificity that fit
these data, at each outcome, and the group that sets each limit.
Specificity must be at least 0.939, because among younger mothers with
earlier births and a term birth only 6.1% have the diagnosis on record,
and false positives alone cannot exceed that. This check makes no
allowance for sampling error, so take the limit as approximate.

### What gives the bounds

``` r

b@extremes[c("bound", "sn0", "sp0", "psi_sn", "NDE", "NIE")]
```

          bound sn0       sp0 psi_sn       NDE      NIE
    1 NIE_lower 0.3 0.9900000      3 1.2946181 1.032278
    2 NIE_upper 0.3 0.9386839      1 0.8462318 1.579244
    3 NDE_lower 0.3 0.9386839      1 0.8462318 1.579244
    4 NDE_upper 0.3 0.9900000      3 1.2946181 1.032278

The lowest direct effect and the highest indirect effect come from the
same parameter set: the lowest sensitivity in the region, no dependence
on the outcome, and the lowest specificity that the data allow.

### The confidence intervals

``` r

round(rbind(NDE = b@analytic_ci$NDE, NIE = b@analytic_ci$NIE), 2)
```

        lower upper se_lower se_upper ci_lower ci_upper n_used_lower n_used_upper
    NDE  0.85  1.29     0.20     0.18     0.51     1.60          200          200
    NIE  1.03  1.58     0.08     0.34     0.91     2.13          200          200

All 200 resamples were used at every limit. Both intervals include 1.

## Reading the result

**Misclassification alone could account for the direct effect, but not
for the indirect effect.** Within this region the direct effect can be
as low as 0.85, below 1. The indirect effect stays above 1, and it could
be much larger than the naive 1.04: up to 1.58. If most cases are
missing from the certificates, a larger part of the association with age
may go through hypertension.

**These data do not establish either effect.** Sampling error comes on
top, and the intervals include 1.

**The direct effect depends on how poor the recording is.** The two
sites of the validation study lead to different answers. Here we exclude
the lower one, first with recording at least as good for preterm births,
then allowing it to be worse:

``` r

narrower <- function(psi_sn_range) {
  fit <- bound_ne(
    data = gesthtn, exposure = "A", mediator = "M_star", outcome = "Y",
    confounders = "C1", misclassified_variable = "mediator",
    sensitivity_region = sensitivity_region(
      sn0_range = c(0.50, 0.70), sp0_range = c(0.90, 0.99),
      psi_sn_range = psi_sn_range, psi_sp_range = c(1, 1)
    ),
    verbose = FALSE
  )
  c(NDE_lower = fit@NDE_lower, NDE_upper = fit@NDE_upper,
    NIE_lower = fit@NIE_lower, NIE_upper = fit@NIE_upper)
}
limits <- rbind(narrower(c(1, 3)), narrower(c(0.5, 3)))
data.frame(sn0 = "0.50 to 0.70", psi_sn = c("1 to 3", "0.5 to 3"), round(limits, 2))
```

               sn0   psi_sn NDE_lower NDE_upper NIE_lower NIE_upper
    1 0.50 to 0.70   1 to 3      1.09      1.29      1.03      1.23
    2 0.50 to 0.70 0.5 to 3      0.88      1.29      1.03      1.52

With sensitivity of at least 0.50, and recording at least as good for
preterm births, the direct effect stays above 1. It needs both
assumptions. The indirect effect stays above 1 in every region here.

## What the bounds do not cover

They allow for misclassification of the mediator only. They still
assume:

- **no unmeasured confounding.** We adjust only for earlier births;
- **no confounder of hypertension and preterm birth that the mother’s
  age affects.** Earlier births may be one, because older mothers have
  had more time for them. If so, this assumption fails;
- **recording that depends on the true value and the outcome alone**,
  not on age or earlier births.

This is an illustration, not an analysis to act on.

The data are a random sample of 5,000 births from 2021;
`system.file("scripts", "prepare_gesthtn.R", package = "medrobust")`
shows how it was made.

## References

- Dietz, P., et al. (2015). *Public Health Reports*, 130(1), 60–70.
  <https://doi.org/10.1177/003335491513000108>. Erratum: 130(3), 192.
  <https://doi.org/10.1177/003335491513000302>
- Hochstedler Webb, K. A., & Wells, M. T. (2025). *Statistical Methods
  in Medical Research*, 34(5), 1037–1059.
  <https://doi.org/10.1177/09622802251316970>
- Imbens, G. W., & Manski, C. F. (2004). Confidence intervals for
  partially identified parameters. *Econometrica*, 72(6), 1845–1857.
  <https://doi.org/10.1111/j.1468-0262.2004.00555.x>
