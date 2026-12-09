# Verification record

The GitHub-hosted drill ran on December 9, 2026. Both release attempts used commit [`30fee997cec51493efe5afdc0b3bb75ae67a61c1`](https://github.com/DmitryLyubaev/github-actions-release-recovery-lab/commit/30fee997cec51493efe5afdc0b3bb75ae67a61c1) and package artifact ID [`16249906098`](https://github.com/DmitryLyubaev/github-actions-release-recovery-lab/actions/runs/48229565291/artifacts/16249906098).

`candidate.tar.gz` SHA-256

```text
c5cfe3102492a2bdc0130d5d21348c89c2e0e1ac59fa1f0aa5dd65c005b1b9ea
```

| Check | Result | Evidence |
| --- | --- | --- |
| Corrupted candidate copy | Digest rejected before the candidate health probe. Stable `/health` returned 200 and `/version` returned `known-good`. | [Attempt 1 evidence artifact](https://github.com/DmitryLyubaev/github-actions-release-recovery-lab/actions/runs/48229565291/artifacts/16249503276), `digest-rejected.txt` |
| Original candidate, initial release | Digest matched. Injected health failure returned 503. Stable `/health` returned 200 and `/version` returned `known-good`. Release exited 69. | [Failed attempt 1](https://github.com/DmitryLyubaev/github-actions-release-recovery-lab/actions/runs/48229565291/attempts/1) |
| Original candidate, failed-job rerun | Same artifact ID and archive SHA-256. Candidate `/health` returned 200. After promotion, stable `/health` returned 200 and `/version` returned `candidate`. | [Recovered attempt 2](https://github.com/DmitryLyubaev/github-actions-release-recovery-lab/actions/runs/48229565291/attempts/2), [attempt 2 evidence artifact](https://github.com/DmitryLyubaev/github-actions-release-recovery-lab/actions/runs/48229565291/artifacts/16249234031) |

The rerun used `gh run rerun 48229565291 --failed`. GitHub lists the previously successful package job in attempt 2 with the same runner and timestamps as attempt 1. Only the release job executed on a new runner. The downloaded `candidate.tar.gz` independently hashed to the digest recorded in both attempts.

[Sanitised excerpts from the original run](release-evidence.md) preserve the package identity and observed checks after GitHub's downloadable artifacts expire.

The local test suite also passed all three checks in a Linux .NET 10.0.404 SDK container with external networking disabled. The hosted stable URL used loopback on disposable GitHub runners. Each release job reconstructed known-good before staging the candidate.

## CV bullet

- Built and verified a GitHub Actions release recovery lab for a .NET 10 service that rejected a corrupted archive, kept the known-good endpoint serving through an injected HTTP 503, and promoted the same SHA-256-verified artifact by rerunning only the failed release job.
