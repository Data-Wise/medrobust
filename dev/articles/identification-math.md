# Method and Identification Mathematics

``` r

library(medrobust)
```

## The method in short

A binary exposure or a binary mediator is recorded with error, and the
error may depend on the outcome. Without the true values, the direct and
indirect effects cannot be computed. If the error rates were known, they
could. `medrobust` therefore works in four steps:

1.  You give a range for each error rate: the **sensitivity region**.
2.  For each set of error rates tried, it recovers the true
    probabilities from the recorded ones.
3.  It drops the sets that the data contradict.
4.  It reports the lowest and highest effect over the sets that remain:
    the **bounds** (Manski, 2003).

## Notation

| Symbol | Meaning |
|----|----|
| $`A, M, Y`$ | true exposure, mediator and outcome, each 0 or 1 |
| $`A^*, M^*`$ | recorded exposure or mediator; only one of the two has error |
| $`C`$ | confounders, as discrete groups; $`c`$ is one group |
| $`Sn_y`$ | sensitivity when $`Y = y`$: probability that a true 1 is recorded as 1 |
| $`Sp_y`$ | specificity when $`Y = y`$: probability that a true 0 is recorded as 0 |
| $`\psi_{sn}, \psi_{sp}`$ | odds ratios that compare the accuracy at $`Y=1`$ with that at $`Y=0`$ |
| $`\Psi`$ | one parameter set, $`(Sn_0, Sp_0, \psi_{sn}, \psi_{sp})`$; `sn0`, `sp0`, `psi_sn`, `psi_sp` in the code |

## The effects

Let $`Y(a, M(a'))`$ be the outcome under exposure $`a`$ with the
mediator at the value it would have under exposure $`a'`$ (Pearl, 2001).
Write $`\mu_{aa'} = E[Y(a, M(a'))]`$. Under the assumptions below, the
**g-formula** gives these means (VanderWeele, 2015):

``` math
\mu_{aa'} = \sum_c P(C=c) \sum_{m} P(M=m \mid a', c)\, P(Y=1 \mid a, m, c).
```

The effects compare them on the scale chosen with `effect_scale`:

| Scale | Natural direct effect (NDE) | Natural indirect effect (NIE) | Total effect | No effect |
|----|----|----|----|----|
| `"OR"` (default) | $`\dfrac{\mu_{10}/(1-\mu_{10})}{\mu_{00}/(1-\mu_{00})}`$ | $`\dfrac{\mu_{11}/(1-\mu_{11})}{\mu_{10}/(1-\mu_{10})}`$ | NDE × NIE | 1 |
| `"RR"` | $`\mu_{10}/\mu_{00}`$ | $`\mu_{11}/\mu_{10}`$ | NDE × NIE | 1 |
| `"RD"` | $`\mu_{10}-\mu_{00}`$ | $`\mu_{11}-\mu_{10}`$ | NDE + NIE | 0 |

These are marginal effects: the means are averaged over the confounders
first and compared afterwards. A marginal odds ratio generally differs
from the coefficient of a logistic model that adjusts for $`C`$.

## Assumptions

The bounds describe the effects only if all of these hold.

**Causal assumptions**, within levels of $`C`$:

- no unmeasured confounding of exposure and outcome, mediator and
  outcome, or exposure and mediator;
- no confounder of mediator and outcome that the exposure affects
  (cross-world independence);
- consistency and positivity.

**Measurement assumptions**:

- **Only one variable has error.** The other of $`A`$ and $`M`$, the
  outcome and the confounders are recorded correctly.
- **The error depends only on the true value and the outcome.** For a
  misclassified mediator, $`M^*`$ is independent of $`(A, C)`$ given
  $`(M, Y)`$. For a misclassified exposure, $`A^*`$ is independent of
  $`(M, C)`$ given $`(A, Y)`$.
- **The true error rates lie in the sensitivity region.**
- **The measurement is informative**: $`Sn_y + Sp_y > 1`$ for both
  values of $`y`$.

The second one is easy to break. Suppose that exposed patients are
examined more closely, so that their disease is recorded more
completely. The sensitivity of $`M^*`$ then depends on $`A`$, and the
bounds can miss the true effect even if both sensitivities lie in the
region.

Confounders are used as exact groups, so continuous ones must be grouped
first;
[Troubleshooting](https://data-wise.github.io/medrobust/dev/articles/troubleshooting.html#nothing-was-tested)
shows how.

## The error model

For a misclassified mediator,

``` math
Sn_y = P(M^*=1 \mid M=1, Y=y), \qquad Sp_y = P(M^*=0 \mid M=0, Y=y),
```

and the same with $`A`$ in place of $`M`$ for a misclassified exposure.
You give the values at $`Y=0`$ and two odds ratios:

``` math
\psi_{sn} = \frac{Sn_1/(1-Sn_1)}{Sn_0/(1-Sn_0)}, \qquad
\psi_{sp} = \frac{Sp_1/(1-Sp_1)}{Sp_0/(1-Sp_0)}.
```

The values at $`Y=1`$ follow:

``` math
Sn_1 = \frac{\psi_{sn}\, Sn_0}{1 - Sn_0 + \psi_{sn}\, Sn_0}, \qquad
Sp_1 = \frac{\psi_{sp}\, Sp_0}{1 - Sp_0 + \psi_{sp}\, Sp_0}.
```

A value above 1 means better accuracy at $`Y=1`$. With
$`\psi_{sn} = \psi_{sp} = 1`$ the error does not depend on the outcome
(non-differential).

## Misclassified mediator

Fix a cell $`(a, c)`$. Let $`x_{my} = P(M=m, Y=y \mid a, c)`$ be the
true probabilities and $`q_{my} = P(M^*=m, Y=y \mid a, c)`$ the recorded
ones. For each $`y`$ separately,

``` math
\begin{pmatrix} q_{1y}\\ q_{0y}\end{pmatrix} =
\begin{pmatrix} Sn_y & 1-Sp_y\\ 1-Sn_y & Sp_y\end{pmatrix}
\begin{pmatrix} x_{1y}\\ x_{0y}\end{pmatrix}.
```

This is the matrix correction of Barron (1977), applied within each
outcome group. The determinant is $`Sn_y + Sp_y - 1`$, so for an
informative measurement

``` math
x_{1y} = \frac{Sp_y\, q_{1y} - (1-Sp_y)\, q_{0y}}{Sn_y + Sp_y - 1}, \qquad
x_{0y} = \frac{Sn_y\, q_{0y} - (1-Sn_y)\, q_{1y}}{Sn_y + Sp_y - 1}.
```

The g-formula then uses

``` math
P(M=1 \mid a, c) = x_{11} + x_{10}, \qquad
P(Y=1 \mid a, m, c) = \frac{x_{m1}}{x_{m1} + x_{m0}}.
```

## Misclassified exposure

Now fix a cell $`(m, y, c)`$. Let $`p_a = P(A=a \mid m, y, c)`$ be the
true and $`p^*_a = P(A^*=a \mid m, y, c)`$ the recorded probabilities.
The same system gives

``` math
p_1 = \frac{Sp_y\, p^*_1 - (1-Sp_y)\, p^*_0}{Sn_y + Sp_y - 1}, \qquad
p_0 = \frac{Sn_y\, p^*_0 - (1-Sn_y)\, p^*_1}{Sn_y + Sp_y - 1}.
```

These are probabilities of the exposure *given* mediator and outcome,
and the g-formula needs the reverse. Mediator and outcome are recorded
correctly here, so the step in between uses their observed frequencies:

``` math
P(a, m, y \mid c) = P(a \mid m, y, c)\, P(m, y \mid c).
```

The two parts of the g-formula follow by summing:

``` math
P(m \mid a, c) = \frac{\sum_y P(a, m, y \mid c)}{\sum_{m', y} P(a, m', y \mid c)}, \qquad
P(Y=1 \mid a, m, c) = \frac{P(a, m, 1 \mid c)}{\sum_y P(a, m, y \mid c)}.
```

Leaving out the weight $`P(m, y \mid c)`$ gives wrong effects, as the
next section shows.

## Check: the formulas recover the effects

This example uses exact probabilities, not a sample. It builds a
population with one confounder, adds error that differs by outcome,
applies the formulas, and compares the effects.

``` r

# P(a, m, y | c) for c = 0, 1; P(C = 1) = 0.4
p_c <- c(0.6, 0.4)
cells <- expand.grid(a = 0:1, m = 0:1, y = 0:1, c = 0:1)
truth <- with(cells, {
  pa <- plogis(-0.4 + 0.5 * c)
  pm <- plogis(-1.0 + 0.9 * a + 0.3 * c)
  py <- plogis(-1.5 + 0.4 * a + 0.9 * m + 0.3 * c)
  dbinom(a, 1, pa) * dbinom(m, 1, pm) * dbinom(y, 1, py)
})
truth <- array(truth, c(2, 2, 2, 2))  # indexed [a, m, y, c], each 0 then 1

# g-formula and odds ratios
effects <- function(p) {
  mu <- function(a, a2) sum(sapply(1:2, function(c) {
    pm <- rowSums(p[a2, , , c]) / sum(p[a2, , , c])
    p_c[c] * sum(pm * p[a, , 2, c] / rowSums(p[a, , , c]))
  }))
  odds <- function(x) x / (1 - x)
  c(NDE = odds(mu(2, 1)) / odds(mu(1, 1)), NIE = odds(mu(2, 2)) / odds(mu(2, 1)))
}

sn <- c(0.80, 0.95)  # at Y = 0, Y = 1
sp <- c(0.92, 0.85)
error <- function(y) matrix(c(sn[y], 1 - sn[y], 1 - sp[y], sp[y]), 2)  # recorded 1, 0
```

``` r

mediator <- exposure <- unweighted <- truth
for (c in 1:2) for (y in 1:2) for (k in 1:2) {
  # Mediator: k is the exposure group
  q <- error(y) %*% truth[k, 2:1, y, c]
  mediator[k, 2:1, y, c] <- solve(error(y), q)

  # Exposure: k is the mediator group
  p_my <- sum(truth[, k, y, c])
  p_star <- error(y) %*% truth[2:1, k, y, c] / p_my
  p_a <- solve(error(y), p_star)
  exposure[2:1, k, y, c] <- p_a * p_my
  unweighted[2:1, k, y, c] <- p_a / 4  # the weight P(m, y | c) left out
}

result <- rbind(
  "True effects" = effects(truth),
  "Mediator recovered" = effects(mediator),
  "Exposure recovered" = effects(exposure),
  "Exposure, weight left out" = effects(unweighted)
)
knitr::kable(result, digits = 4)
```

|                           |    NDE |    NIE |
|:--------------------------|-------:|-------:|
| True effects              | 1.4657 | 1.2092 |
| Mediator recovered        | 1.4657 | 1.2092 |
| Exposure recovered        | 1.4657 | 1.2092 |
| Exposure, weight left out | 1.4915 | 0.9841 |

With the right error rates and no sampling error, both paths return the
true effects. In a study you have neither, which is why the package
reports bounds and intervals.

## Which error rates the data contradict

The recovered probabilities cannot be negative. Setting the numerators
above to at least 0 gives one rule for every cell, given
$`Sn_y + Sp_y > 1`$:

``` math
1 - Sp_y \;\le\; P(\text{recorded } 1 \mid \text{cell}, Y=y) \;\le\; Sn_y .
```

- **Misclassified mediator**: $`P(M^*=1 \mid a, y, c)`$, for each
  exposure, outcome and confounder group.
- **Misclassified exposure**: $`P(A^*=1 \mid m, y, c)`$, for each
  mediator, outcome and confounder group.

The reason is simple. If nobody in the group had the true value 1, a
share $`1 - Sp_y`$ would still be recorded as 1 by mistake. If everybody
had it, a share $`Sn_y`$ would be. The recorded share must lie between
the two. A parameter set that breaks the rule in any cell is
**falsified**.

You can read the rule from a table. In the [gestational hypertension
data](https://data-wise.github.io/medrobust/dev/articles/gesthtn-bounds.md)
the recorded shares are:

``` r

data("gesthtn")
share <- aggregate(M_star ~ A + C1 + Y, data = gesthtn, FUN = mean)
range_y <- aggregate(M_star ~ Y, data = share, FUN = range)
knitr::kable(
  data.frame(Y = range_y$Y, Lowest = range_y$M_star[, 1], Highest = range_y$M_star[, 2]),
  digits = 3
)
```

|   Y | Lowest | Highest |
|----:|-------:|--------:|
|   0 |  0.061 |   0.103 |
|   1 |  0.134 |   0.286 |

At $`Y=0`$ the lowest share is 0.061, so $`Sp_0`$ must be at least
0.939.
[`check_compatibility()`](https://data-wise.github.io/medrobust/dev/reference/check_compatibility.md)
applies the same rule:

``` r

sp0_limit <- 1 - range_y$M_star[1, 1]
check <- function(sp0) {
  check_compatibility(
    data = gesthtn, exposure = "A", mediator = "M_star", outcome = "Y", confounders = "C1",
    misclassified_variable = "mediator",
    psi = list(sn0 = 0.90, sp0 = sp0, psi_sn = 1, psi_sp = 3)
  )@compatible
}
c(just_below = check(sp0_limit - 0.002), just_above = check(sp0_limit + 0.002))
```

    just_below just_above
         FALSE       TRUE 

Three limits of this check:

- **It ignores sampling error.** The recorded shares are estimates. In
  small cells the true error rates can be falsified by chance, so
  “falsified” means contradicted by these data, not ruled out.
- **Small cells are not tested.** The limit is 5 rows (`min_cell_size`)
  in each group $`(m, y, c)`$ for a misclassified exposure, and in each
  group $`(a, c)`$ for a misclassified mediator. The outcome groups
  within $`(a, c)`$ are not checked for size, so one with very few rows
  can falsify a parameter set by chance. With a cell below the limit,
  [`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
  returns `NA` bounds and
  [`check_compatibility()`](https://data-wise.github.io/medrobust/dev/reference/check_compatibility.md)
  returns `NA`, unless a tested cell already contradicts the values.
- **Compatible does not mean correct.** Usually many parameter sets
  satisfy the rule.

The informative-measurement condition is an assumption, not something
the data can show. The package counts parameter sets that break it as
falsified;
[`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
requires $`Sn_y + Sp_y > 1.01`$.

## The bounds

Let $`\mathcal{F}`$ be the parameter sets that were tried and not
falsified. For each effect,

``` math
\hat L = \min_{\Psi \in \mathcal{F}} \widehat{\text{effect}}(\Psi), \qquad
\hat U = \max_{\Psi \in \mathcal{F}} \widehat{\text{effect}}(\Psi).
```

Two separate errors remain, and each needs its own remedy:

|  | Search error | Sampling error |
|----|----|----|
| Cause | Only some points of the region are tried | The data are a sample |
| Effect | The bounds are too narrow, never too wide | The bounds are too low or too high |
| More data help? | No | Yes |
| What to do | Use the default [search of the edges](https://data-wise.github.io/medrobust/dev/articles/grid-search-algorithms.md) | Add confidence intervals |

With more data, the bounds settle on an interval and in general not on
one number, unless the region is a single parameter set.

## Confidence intervals

The bounds are estimates, not a confidence interval, and have no
coverage level. When they are narrow compared with their standard
errors, they often miss the true effect. The interval of Imbens and
Manski (2004) widens both ends:

``` math
\bigl[\hat L - k\,\widehat{\mathrm{SE}}(\hat L),\; \hat U + k\,\widehat{\mathrm{SE}}(\hat U)\bigr],
```

where $`k`$ solves, for confidence level $`1-\alpha`$,

``` math
\Phi\!\left(k + \frac{\hat U - \hat L}{\max\{\widehat{\mathrm{SE}}(\hat L), \widehat{\mathrm{SE}}(\hat U)\}}\right) - \Phi(-k) = 1-\alpha .
```

For a 95% interval, $`k`$ lies between 1.645 (wide bounds) and 1.960
(bounds of zero width).

- **What it covers.** The interval is for the true effect, which lies
  somewhere between the limits. It is not a 95% confidence set for the
  whole range between them.
- **Standard errors.**
  [`bound_ci()`](https://data-wise.github.io/medrobust/dev/reference/bound_ci.md),
  and `bound_ne(ci_method = "analytic")`, resample the data 200 times by
  default. Each time they repeat a short search. With the older searches
  they recompute the effect only at the two parameter sets that gave the
  limits.
- **Lost resamples.** A resample that contradicts the whole region
  cannot be used, nor, with the older searches, one that contradicts its
  parameter set. The result gives the number used, and a warning appears
  when more than 10% are lost
  ([Troubleshooting](https://data-wise.github.io/medrobust/dev/articles/troubleshooting.html#lost-resamples)).
- **What it leaves out.** The interval does not allow for search error
  or for a wrong sensitivity region.

[Getting
started](https://data-wise.github.io/medrobust/dev/articles/introduction.md)
shows a complete analysis with intervals.

## References

- Barron, B. A. (1977). The effects of misclassification on the
  estimation of relative risk. *Biometrics*, **33**(2), 414–418.
  <https://doi.org/10.2307/2529795>
- Imbens, G. W., & Manski, C. F. (2004). Confidence intervals for
  partially identified parameters. *Econometrica*, **72**(6), 1845–1857.
  <https://doi.org/10.1111/j.1468-0262.2004.00555.x>
- Manski, C. F. (2003). *Partial Identification of Probability
  Distributions.* Springer.
- Pearl, J. (2001). Direct and indirect effects. *Proceedings of the
  17th Conference on Uncertainty in Artificial Intelligence*, 411–420.
  Reprinted in 2022: <https://doi.org/10.1145/3501714.3501736>
- Tofighi, D. (2026). A Semiparametric Bounding Framework for Causal
  Mediation Effects Under Differential Misclassification of the
  Mediator. *Manuscript in preparation.* (Misclassified mediator only.)
- VanderWeele, T. J. (2015). *Explanation in Causal Inference: Methods
  for Mediation and Interaction.* Oxford University Press.
