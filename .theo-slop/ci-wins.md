# CI execution time

One opportunity in `.github/workflows/ci.yml` lines 3-24. A superseded PR run can continue all seven matrix jobs. Group pull_request runs by workflow and PR number with cancel-in-progress enabled. Use a unique run ID for other events to preserve push coverage.

If cancellation precedes all seven ERT steps, the measured local median of 1.1358185 s per invocation gives **7.9507295 runner-seconds** of avoidable ERT work per stale matrix at that rate. This estimate uses one Emacs version and source loading. Actual hosted times vary. Completed jobs save zero. Parallel jobs overlap, so the sum measures compute. Queue wait, setup, build and lint are excluded.

No explicit timeout bounds a stuck job beyond the runner default. A tighter limit needs hosted duration data. The push and PR triggers can overlap, but may test different merge states. Each version runs one make check with one build prerequisite. No Nix, Cargo, forced serial build or source compilation of CI tools appears. Keg uses a shallow clone. No dependency cache is configured and no repeatable cache gain is measured.

Both action references use release tags matching actions.lock. No workflow edits. WORKFLOW_ACTIONS_LOCK_NEEDED: no
