## R CMD check results

0 errors | 0 warnings | 0 notes (local)

## Test environments

- macOS 27.0 (local, aarch64), R 4.5.2, `--as-cran`
- win-builder: not yet run for this version

## Submission notes

Some results change, and six functions are removed. NEWS.md lists each change and
why.

- Standard errors were too small for questions in clusters of uneven size. They now
  use the CR2 variance with Satterthwaite degrees of freedom.
- `ev_unpaired()` and `ev_resample()` now allow for clusters.
- `ev_power()`, `ev_mde()` and `ev_judge_power()` asked for too few questions or
  labels in some cases.
- `ev_cluster()`, `ev_bootstrap()`, `ev_rank()`, `ev_elo()`, `ev_judge_agreement()`
  and `ev_variance_reduction()` are removed. NEWS.md names a replacement for each.

There are no API calls, no network access and no bundled data.

There are no reverse dependencies.
