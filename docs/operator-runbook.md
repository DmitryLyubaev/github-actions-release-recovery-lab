# Operator runbook

## Start the drill

Run `Release recovery` from the repository's **Actions** tab or use GitHub CLI from the clone with an account that can start workflows.

```bash
gh workflow run release-recovery.yml --ref main
gh run list --workflow release-recovery.yml --limit 5
```

Set `run_id` to the run ID shown by `gh run list`. Wait for both jobs to finish, then inspect attempt 1.

```bash
gh run view "$run_id" --attempt 1
gh run view "$run_id" --attempt 1 --log-failed
```

## Establish the failure and impact

- Confirm **Package once** passed. In the package job summary, note the commit, artifact ID, and candidate SHA-256. The release job identity should show those same values.
- In the negative check, confirm `digest_gate=rejected`, `promotion=blocked`, and `stable.after.version=known-good`. A digest rejection returns code `65`, which the negative check expects and treats as a pass.
- In **Check health and promote the candidate**, confirm the original archive passed the digest gate, `candidate.injected_failure=1`, and `candidate.health=503`. Exit code `69` is expected on attempt 1.
- Check that `stable.after.health=200` and `stable.after.version=known-good` followed the failed candidate probe. These are observations of the loopback gateway after the failure.

## Recover the release

Use **Re-run failed jobs** in the workflow UI or run:

```bash
gh run rerun "$run_id" --failed
gh run watch "$run_id" --exit-status
gh run view "$run_id" --attempt 2
gh run view "$run_id" --attempt 2 --log
```

Confirm that the release job reran, and compare its package artifact ID and `candidate.digest.actual` to attempt 1. The retry creates a fresh runner and reconstructs known-good at startup. Inside the same run, GitHub increments the attempt number and the release logic clears the injected fault. The successful package job supplies the same outputs to the retry. [GitHub Docs on re-running jobs](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/re-run-workflows-and-jobs)

Close the drill when the recovered attempt records `candidate.health=200`, `stable.after.health=200`, `stable.after.version=candidate`, and `promotion=succeeded`. The run's artifacts include separate text evidence for each attempt with a requested retention of 14 days.

## Handle a different failure

| Observation | Operator action |
| --- | --- |
| Wrong commit, artifact ID, or candidate digest | Stop the release and inspect the package job and release identity. Use the original verified artifact for a recovery drill. |
| Artifact missing or expired | Start a fresh drill and capture the new ID and digest. A new build has separate evidence. |
| Candidate fails health again | Inspect the release step and check the stable version before any further retry. Attempt 2 clears the scheduled lab injection, so an additional failure needs diagnosis. |
| Post-promotion stable check fails | Check `stable.rollback.health` and `stable.rollback.version` for the known-good route and inspect the stable and candidate probe results. |

The processes run on loopback and are cleaned up on script exit. Each GitHub job uses a disposable runner. The stable route and the active slot file exist only inside that job.
