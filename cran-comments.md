## R CMD check results

0 errors | 0 warnings | 0 notes (local)

## Test environments

- macOS 27.0 (local, aarch64), R 4.5.2, `--as-cran`
- win-builder: not yet run for this version

## Submission notes

This is a patch release (0.1.0 to 0.1.1) correcting results and one citation.

- The Description credited the power-tuned prediction-powered estimator to the
  wrong authors. It now cites Angelopoulos, Duchi and Zrnic (2026), with the
  journal DOI <doi:10.1214/26-AOAS2215>, which resolves.
- `ev_judge_debias()` no longer clips its tuning coefficient to [0, 1], which
  the method does not require and which cost precision.
- `ev_power()` and `ev_mde()` now use the non-central t distribution and
  reproduce `stats::power.t.test()` exactly; a clustered pilot can no longer
  have its design effect applied twice.
- Smaller fixes to `ev_judge_agreement()`, `ev_judge_power()` and the
  `ev_elo()` print method, and warnings where a cluster column is ignored.

NEWS.md lists each change and why. All computation remains pure: no API calls,
no network access, no bundled data, and no new dependencies.

## Verification

Correctness is verified against independent implementations where they exist:
`ev_score()`, `ev_paired()` and `ev_unpaired()` against `stats::t.test()`, the
cluster-robust variance against `sandwich::vcovCL()` (used conditionally via
`skip_if_not_installed()`), `ev_power()` and `ev_mde()` against
`stats::power.t.test()`, and the Bradley-Terry gap standard error against a
direct refit. The remaining estimators are checked by simulation. One
long-running simulation test is wrapped in `skip_on_cran()`.

There are no reverse dependencies.
