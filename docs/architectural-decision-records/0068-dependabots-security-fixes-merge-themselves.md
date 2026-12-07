# 0068. Dependabot's security fixes below a major merge themselves, through the auto-merge module

- Status: Accepted. Supersedes [0056](0056-one-renovate-preset-for-every-repo.md) in part: no repo keeps an auto-merge workflow, and the module goes. Supersedes [0063](0063-dependabot-security-updates-stay-on.md) in part: an indirect dependency's fix waits for TJ. Reinstates [0029](0029-auto-merge-module-takes-the-callers-token.md)
- Date: 2026-12-07
- Decider: TJ, 2026-12-07, asked why zimmertr/bluebird#1017 and #1020 had not merged: "I want dependency PRs to auto-merge if possible", then choosing "Build it in yggdrasil" over merging them by hand.
- Issues and PRs: zimmertr/bluebird#1017, zimmertr/bluebird#1020
- Cited in code as: decision record 0068, in `.github/workflows/auto-merge.yml`
- Guide: [`CLAUDE.md`](../../CLAUDE.md), Rules, "One YAML file per repo and per org"

## Context

[0056](0056-one-renovate-preset-for-every-repo.md) moved every repo to Renovate, which merges its own updates, and deleted the auto-merge module with its last caller. [0063](0063-dependabot-security-updates-stay-on.md) then kept Dependabot's security updates on, because only Dependabot fixes an indirect dependency, and accepted that those fixes wait for TJ. Two of them sat green and unmerged in Bluebird for six days, and TJ asked for them to merge themselves.

## Decision

- The `auto-merge` module is back, as [0029](0029-auto-merge-module-takes-the-callers-token.md) left it: the caller passes its own merge token, a Dependabot secret, and a patch or minor update by `dependabot[bot]` is armed to squash-merge once the required checks pass. A major waits for TJ.
- It posts no comment. GitHub shows on the PR that auto-merge is on, so `GITHUB_TOKEN` needs only `pull-requests: read`.
- It merges at once when the checks are already green, where GitHub refuses `--auto`, as the release module's bump PRs do.
- A repo takes the module by adding a caller and the secret. Bluebird is the first.
- Renovate's own updates are unchanged: it arms its own PRs.

## Evidence

- 2026-12-07: in the 26 days since Bluebird moved to Renovate on 2026-11-11, Dependabot opened three PRs there: #939, which closed itself when Renovate's #940 merged, and #1017 and #1020, both on packages only `frontend/tools/eslint/package-lock.json` names. Both had every check green since 2026-12-01 and no auto-merge armed.
- 2026-11-21 (record 0063): 22 of the 29 Dependabot alerts ever raised across TJ's repos were on indirect dependencies.
- 2026-12-07: the commit on #1017 carries `dependency-type: indirect` and no `update-type`. `dependabot/fetch-metadata` v3.1.0 then works the type out from the versions in "Bumps X from A to B." (`calculateUpdateType` in `src/dependabot/update_metadata.ts`), so the patch and minor test still holds for a security update.
- 2026-11-05 ([`docs/DATA.md`](../DATA.md#github)): a merge made with `GITHUB_TOKEN` starts no `on: push` workflow, which is why the caller passes a token of its own.

## Alternatives rejected

- **Leave them for TJ**, as 0063 had it: about one PR every week or two, each a click, and a security fix that waits for a person.
- **Renovate's `lockFileMaintenance`**, with Dependabot's security updates off: 0063 rejected it, because it can pull in an indirect release younger than the seven-day wait.
- **The App's key in each repo**, so the merge is the bot's: 0029 rejected it. The App has admin on every repo it is installed on, and any run Dependabot starts in the repo could read the key.
- **Keep the comment.** It needs `pull-requests: write` for something the PR already shows.

## Consequences

- A repo that wants the merges adds a caller and a Dependabot secret holding a token that can merge there. Without both, its Dependabot PRs wait as before.
- A major, and a calendar-versioned package's year change, which the metadata reads as one ([`docs/DATA.md`](../DATA.md#github)), still wait for TJ.
- Each merge releases like any other, so a caller gets one release for every fix.
