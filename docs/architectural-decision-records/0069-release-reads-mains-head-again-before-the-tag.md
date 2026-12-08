# 0069. The release module reads main's head again right before the tag

- Status: Accepted. Supersedes [0053](0053-release-only-from-mains-newest-commit.md) in part: the check ran once, in `Version`, and the 403's cause was unknown
- Date: 2026-12-07
- Decider: TJ, 2026-12-07: "Figure it out.", then "Raise the PR" to the proposal to repeat the check in `Tag and Release`.
- Issues and PRs: #58, #PRNUMBER
- Cited in code as: record 0069, in `.github/workflows/release.yml`
- Guide: [`docs/USAGE.md`](../USAGE.md#in-a-consuming-repo), [`docs/CONFIGURATION.md`](../CONFIGURATION.md#releaseyml)

## Context

Record 0053 reads main's head once, in the `Version` job. The images then build and scan for about two and a half minutes before `Tag and Release` runs. A merge that lands in that time gets past the check, and the run tags a commit that is no longer main's newest. When that merge changed a file under `.github/workflows`, the tag failed with `HTTP 403: Resource not accessible by integration`, and the run ended red with its image pushed and no release.

## Decision

- `Tag and Release` reads main's head from the API again, in the same step as `gh release create` and right before it.
- When main has moved, the step writes the same line as the `Version` job ("Releases nothing: main has moved past this commit, and the release from main's newest commit includes it."), makes no tag, and the job passes.
- The job has a `released` output. `Push Chart` and `Deploy Bump` run on `released == 'true'`, where they used to run on the job's result, so neither follows a run that tagged nothing.
- The release from main's newest commit waits on this run in the caller's `concurrency` group, then releases both changes.

## Evidence

- 2026-11-14, https://github.com/zimmertr/hevy-garmin-sync/actions/runs/43550570646: `Version` passed at 03:14 UTC. A merge that changed `.github/workflows/pr.yml` and added `pr-preview.yml` reached main at 03:16:55. The tag failed with the 403 at 03:17.
- 2026-12-08 UTC, https://github.com/zimmertr/hevy-garmin-sync/actions/runs/47978357629: `Version` passed at 03:23:34. Renovate's yggdrasil bump, which changed nine workflow files, reached main at 03:25:53. The tag failed with the 403 at 03:26:00.
- 2026-11-10, https://github.com/zimmertr/hevy-garmin-sync/actions/runs/42876099619, the run in record 0053: the same 403, on a commit that Dependabot's workflow bumps had moved main past.
- 2026-11-25, hevy-garmin-sync v0.17.0: a merge that changed nothing under `.github` reached main at 22:42:42 UTC, and the release for the commit before it was made at 22:43:57 with no error. So main moving alone doesn't cause the 403.
- 2026-12-07: GitHub documents no such rule. It is read from those four runs: the job's `GITHUB_TOKEN` never holds the Workflows permission ([DATA.md](../DATA.md#github)), and it seems to be refused a tag on a commit whose workflow files differ from main's.

## Alternatives rejected

- Tagging with a token that holds the Workflows permission: it would finish a release already behind main, which record 0053 rules out, and add a credential to every caller.
- Tagging before the build: a failed build or a failed scan would leave a release with no image, and the scan is there to stop the tag.
- Failing the job when main has moved: a red run that needs nothing done, since the next run releases the change.
- Leaving it: Renovate's yggdrasil bumps change every workflow file and merge themselves, so any consumer's release that is building when one lands fails this way.

## Consequences

- A merge that lands in the second or two between the read and the tag still gets through. The window was two and a half minutes.
- A run that stops at the tag leaves its image in GHCR at that version with no release. The next run's push replaces it when it lands on the same version, and otherwise it stays unused.
- "Re-run failed jobs" on an old run whose tag is made still reads nothing, as in record 0053.
- No test covers the step. It is a few lines of the runner's own `gh` inside the workflow, like the `Version` job's check, and a consumer's next overtaken release is what shows it works.
