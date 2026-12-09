# Archived release drill evidence

These excerpts come from the [original GitHub Actions drill](https://github.com/DmitryLyubaev/github-actions-release-recovery-lab/actions/runs/48229565291) on 9 December 2026. They retain the artifact identity and outcome fields. The [verification record](verification.md) links to the original attempt pages.

## Corrupt copy rejected on attempt 1

Selected lines from `digest-rejected.txt`.

```text
candidate.digest.expected=c5cfe3102492a2bdc0130d5d21348c89c2e0e1ac59fa1f0aa5dd65c005b1b9ea
candidate.digest.actual=41e8e20482ee69bc4edf6828265800dc35904b93c8bd02a0a047c844226e8075
digest_gate=rejected
stable.after.health=200
stable.after.version=known-good
promotion=blocked
```

## Original candidate failed health on attempt 1

Selected lines from `identity.txt` and `release.txt`.

```text
commit=30fee997cec51493efe5afdc0b3bb75ae67a61c1
package.artifact.id=16249906098
candidate.digest.actual=c5cfe3102492a2bdc0130d5d21348c89c2e0e1ac59fa1f0aa5dd65c005b1b9ea
digest_gate=accepted
candidate.injected_failure=1
candidate.health=503
stable.after.health=200
stable.after.version=known-good
promotion=blocked
```

## Failed-job rerun promoted the original candidate on attempt 2

Selected lines from `identity.txt` and `release.txt`.

```text
commit=30fee997cec51493efe5afdc0b3bb75ae67a61c1
package.artifact.id=16249906098
candidate.digest.actual=c5cfe3102492a2bdc0130d5d21348c89c2e0e1ac59fa1f0aa5dd65c005b1b9ea
digest_gate=accepted
candidate.injected_failure=0
candidate.health=200
stable.after.health=200
stable.after.version=candidate
promotion=succeeded
```
