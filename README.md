# GitHub Actions release recovery lab

Run a .NET 10 release drill on a disposable GitHub-hosted runner. Build the candidate once, record its SHA-256, and exercise a failed release followed by a failed-job rerun of the same package.

The example uses minimal ASP.NET Core, Bash, and `curl`. A loopback gateway serves `/health` and `/version` from the active slot. The lab packages known-good and candidate from the same sample source with different release markers. Each release job reconstructs all three processes on a fresh runner. Promotion changes the gateway's active slot within that runner. The runner and its endpoints disappear when the job ends.

## Two-minute walkthrough

Open the two completed attempts and the archive digest from the [verification record](docs/verification.md) before presenting.

| Step | Candidate | Stable URL |
| --- | --- | --- |
| Start release | Awaiting verification | `known-good`, HTTP 200 |
| Feed a corrupt copy to the digest gate | SHA-256 mismatch, unpack blocked | `known-good`, HTTP 200 |
| Attempt 1 with the original archive | SHA-256 matched, injected HTTP 503 | `known-good`, HTTP 200 |
| Rerun the failed release job | Same artifact ID and SHA-256, HTTP 200 | `candidate`, HTTP 200 |

1. **0:00-0:25.** Open the package job. It publishes the known-good fixture and the candidate archive, hashes both, and uploads one GitHub Actions artifact. Point to the candidate digest and artifact ID.
2. **0:25-0:50.** Show the negative check in attempt 1. The release job changes a temporary copy of the candidate archive and rejects it at the digest gate before extraction.
3. **0:50-1:20.** Show the original candidate in attempt 1. Its digest matches, then the injected failure returns HTTP 503. The active slot still serves known-good and the release job exits with code `69`.
4. **1:20-2:00.** Show the failed-job rerun. Attempt 2 downloads the same artifact, confirms the same digest, and sees the candidate return HTTP 200. The release job switches the active slot and verifies that the stable URL serves `candidate`.

## Run locally

Use Linux or WSL with the .NET 10 SDK, Bash, `curl`, GNU `tar`, and GNU coreutils. From the repository root run:

```bash
bash scripts/build.sh .lab-artifacts
read -r baseline_sha _ < .lab-artifacts/SHA256SUMS
read -r candidate_sha _ < <(tail -n 1 .lab-artifacts/SHA256SUMS)
bash tests/recovery.sh all .lab-artifacts "$baseline_sha" "$candidate_sha" .lab-artifacts/evidence
```

The command runs three checks and saves text evidence for each case. The stable gateway defaults to `http://127.0.0.1:19480`. Set `RECOVERY_STABLE_PORT`, `RECOVERY_BASELINE_PORT`, and `RECOVERY_CANDIDATE_PORT` before running the lab if ports `19480` through `19482` are occupied.

Use the [operator runbook](docs/operator-runbook.md) to run and recover the GitHub Actions drill. The [verification record](docs/verification.md) links to the hosted failure and recovery attempts.
