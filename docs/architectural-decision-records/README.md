# Architectural decision records

One file for each decision that shapes the system: what was decided, when, who decided, and the evidence that settled it. A record sits beside the `CLAUDE.md` rule that states the decision today and does not replace it. The guide tells a session what to do. The record keeps why, and since when.

## Write a record

- Write one for a decision that shapes the system: what yggdrasil is and holds, how versions and releases reach consumers, identity and credentials, the security guards, the Terraform design, and how the repo itself is worked on. A module's inputs, defaults and the actions it uses are not records: they live in [`docs/CONFIGURATION.md`](../CONFIGURATION.md) and the workflow's comments. Record: [0036](0036-records-only-for-system-decisions.md)
- Copy [`0000-template.md`](0000-template.md) to `NNNN-slug.md` with the next free number. Numbers have four digits and are never reused. The slug is the decision in a few lowercase words joined by hyphens.
- The title is the decision, as one sentence.
- Take the date and the decider from the conversation or issue that settled it, quoting the decider where the words exist. When nothing records them, use the merge date and the author of the PR that shipped it, and say that git is the source.
- Give every observation the date it was made.
- `Cited in code as` lists the issue and PR numbers that source comments cite for the decision, so a search for `#20` finds the record and the code together.
- Link the record from its `CLAUDE.md` rule as ` Record: [NNNN](docs/architectural-decision-records/NNNN-slug.md)`, right after the sentence that states the decision.
- A decision ships in the same PR as its record. A PR that makes a decision that shapes the system without one is not done.

## Cite a record

A record is evidence, not authority. Cite it for its measurements and its reasons, never as a rule that forbids a change. When today's facts call for a different answer, the new judgement is a superseding record. TJ, 2026-10-21: "We only make decisions based on technical problems and UX. Not old ADRs."

## Supersede a record

A new record that reverses an old one says `Supersedes NNNN` in its status line. The old record changes its status line to `Superseded by NNNN` and nothing else. The `CLAUDE.md` link moves to the new record in the same PR.

## Index

| Record | Decision | Date | Status |
|---|---|---|---|
| [0001](0001-one-public-gpl-3-monorepo.md) | yggdrasil is one public GPL-3.0 repo for the shared CI modules and the Terraform that manages TJ's repos and orgs | 2026-11-05 | Accepted. Superseded in part by 0057 |
| [0002](0002-callers-bring-their-own-config.md) | Each caller passes its own configuration to a module as inputs | 2026-11-05 | Accepted |
| [0003](0003-dependency-config-stays-per-repo.md) | Dependency config stays in each repo, and only the auto-merge is shared | 2026-11-05 | Superseded by 0056 |
| [0004](0004-one-version-for-every-module.md) | Every module shares one SemVer, released only when a module path changes, and callers pin the commit | 2026-11-05 | Accepted, except the breaking-change check (0025) |
| [0005](0005-every-repo-is-production.md) | Every consumer is production: each takes a release the day it ships, and patch and minor bumps merge themselves | 2026-11-05 | Superseded by 0023 |
| [0006](0006-shared-conventions-ship-as-defaults.md) | The versioning, PR title and scan conventions ship from yggdrasil as defaults a caller can override | 2026-11-05 | Accepted. Superseded in part by 0067 |
| [0007](0007-one-bot-identity.md) | Automation writes as the GitHub App zimmertr-yggdrasil-bot, with a token minted per run, and yggdrasil has no PAT | 2026-11-05 | Accepted |
| [0008](0008-terraform-plan-on-pr-apply-on-merge.md) | Terraform plans on every PR and applies on merge, with state in HCP Terraform org Yggdrasil-Org | 2026-11-05 | Accepted |
| [0009](0009-providers-in-scope.md) | Terraform manages GitHub, Docker Hub and Cloudflare, and ArtifactHub is documented, not managed | 2026-11-05 | Superseded in part by 0040 |
| [0010](0010-safe-in-public.md) | Terraform manages settings, never a repo's files, and plans run only on yggdrasil's own branches | 2026-11-05 | Superseded in part by 0041 |
| [0011](0011-guardrails-as-code.md) | CI refuses breaking changes without `!`, settings that weaken security, and destroys without a label | 2026-11-05 | Accepted, except the breaking-change check (0025), the schema and the destroy gate (0035) |
| [0012](0012-one-file-per-repo-and-org.md) | Each managed repo and org is one YAML file that names a profile, and new repos start from a template | 2026-11-05 | Accepted, except the profiles (0035) and the file layout (0043) |
| [0013](0013-workflows-before-terraform.md) | The modules ship and are proven on hevy-trainer-sync before any Terraform, with one issue per phase | 2026-11-05 | Accepted |
| [0014](0014-foundation-by-hand-then-imported.md) | yggdrasil's own settings are set by API now and imported into Terraform in #8 | 2026-11-05 | Done (#57) |
| [0015](0015-skills-live-in-ai-config.md) | Shared skills live only in zimmertr/ai-config, and a repo-specific skill lives only in its repo | 2026-11-05 | Accepted |
| [0016](0016-pr-plans-keep-the-admin-token-for-now.md) | PR plans run with the App's full token for now | 2026-11-05 | Superseded by 0044 |
| [0017](0017-docs-and-records.md) | Every change updates its docs page in the same PR, and every decision gets a record here | 2026-11-05 | Accepted, except a record for every decision (0036) |
| [0018](0018-checks-run-through-make-in-pinned-containers.md) | Every check runs through a make target in a container pinned by digest, the same way locally and in CI | 2026-11-05 | Accepted, except the Terraform plan and apply (0044) |
| [0019](0019-community-tools-hold-workflows-and-docs.md) | zizmor, lychee and a grep hold every workflow and doc to the repo's rules, instead of a custom check | 2026-11-05 | Accepted |
| [0020](0020-pr-titles-checked-by-a-community-action.md) | PR titles are checked by action-semantic-pull-request, against the same types GitVersion reads | 2026-11-05 | Superseded by 0067 |
| [0021](0021-dependabot-with-app-auto-merge.md) | Dependabot updates actions and tool images weekly, and its patch and minor updates merge themselves as the App | 2026-11-05 | Superseded by 0056 |
| [0022](0022-modules-load-their-own-files-from-the-job-context.md) | A module loads its own files by checking out `job.workflow_repository` at `job.workflow_sha` | 2026-11-05 | Accepted |
| [0023](0023-releases-bake-three-days.md) | Every consumer is production: each takes a release once it is three days old, and patch and minor bumps merge themselves | 2026-11-05 | Accepted. Supersedes 0005. Superseded in part by 0056 |
| [0024](0024-terraform-providers-and-new-repos.md) | Terraform creates each new repo from the template, protects it with a ruleset, and fills the GitHub provider's gaps with Mastercard/restapi | 2026-11-05 | Accepted |
| [0025](0025-no-breaking-change-check.md) | No breaking-change check: each caller's own CI catches a breaking release | 2026-11-05 | Accepted |
| [0026](0026-modules-carry-only-what-callers-use.md) | The modules carry only what hevy-trainer-sync and Bluebird use today, in shell, `jq` and `yq`, with no Python | 2026-11-05 | Superseded in part by 0037 |
| [0027](0027-release-module.md) | The release module runs GitVersion's image, previews each PR's version, and makes the tag and release in one `gh release create` | 2026-11-05 | Accepted. Superseded in part by 0067 |
| [0028](0028-pr-title-module-is-yggdrasils-own-check.md) | The pr-title module is yggdrasil's own PR Title workflow, callable with `workflow_call` | 2026-11-05 | Accepted |
| [0029](0029-auto-merge-module-takes-the-callers-token.md) | The auto-merge module takes each caller's own merge token, not the App's key | 2026-11-05 | Accepted. Superseded by 0056, reinstated by 0068 |
| [0030](0030-docker-build-module.md) | The docker-build module builds `linux/amd64` only, takes the smoke test as a script, and is tested on an empty image | 2026-11-05 | Accepted, except parts 0034 replaces |
| [0031](0031-image-scan-module.md) | The image-scan module takes a JSON list of images, scans each once, and converts the report to SARIF | 2026-11-05 | Accepted, except parts 0034 replaces |
| [0032](0032-release-module-builds-the-images.md) | The release module builds every image from one JSON list, scans each platform by digest, and releases only after every scan | 2026-11-05 | Accepted, except parts 0034 replaces |
| [0033](0033-release-module-bumps-deploys-with-yq.md) | The release module points each deploy repo at the release with `yq`, through one self-merging PR per file | 2026-11-06 | Accepted. Superseded in part by 0067 |
| [0034](0034-community-actions-over-shell.md) | The modules use a maintained action or input wherever one does what a shell step did | 2026-11-06 | Accepted. Superseded in part by 0067 |
| [0035](0035-terraform-guards-itself.md) | The github stack guards itself with typed variables, preconditions and `archive_on_destroy`, with no schema, profile files or destroy label | 2026-11-06 | Accepted, except the per-feature preconditions (0043) |
| [0036](0036-records-only-for-system-decisions.md) | A decision record is written only for a decision that shapes the system | 2026-11-06 | Accepted |
| [0037](0037-lint-module.md) | A lint module runs actionlint, zizmor and Semgrep in every repo, in the images `compose.yml` pins | 2026-11-06 | Accepted. Supersedes 0026 in part |
| [0038](0038-consumers-take-a-trimmed-set-of-repo-files.md) | A repo moving onto the modules takes a trimmed set of `initialize-project`'s repo files once, and adds the rest as later work reaches it | 2026-11-06 | Superseded in part by 0041 and 0055 |
| [0039](0039-private-repos-run-the-checks-without-requiring-them.md) | A private repo runs the shared checks without requiring them, and has no auto-merge, while TJ's account is on GitHub Free | 2026-11-06 | Accepted. Superseded in part by 0061 |
| [0040](0040-no-artifacthub.md) | TJ's Helm charts are not listed on ArtifactHub, and yggdrasil documents no ArtifactHub steps | 2026-11-06 | Accepted. Supersedes 0009 in part |
| [0041](0041-one-source-for-community-health-files.md) | The issue templates and security policy live once, in yggdrasil, and Terraform writes them into each owner's `.github` repo | 2026-11-06 | Accepted. Supersedes 0038 and 0010 in part. Superseded in part by 0049 and 0055 |
| [0042](0042-terraform-module.md) | A terraform module runs fmt, validate, test, tflint and Trivy in every repo with Terraform, in the images `compose.yml` pins | 2026-11-06 | Accepted. Superseded in part by 0062 |
| [0043](0043-repo-files-hold-no-security-settings.md) | A repo's file holds no security setting: the repo module turns each one on, and the stack refuses any key or owner it doesn't know | 2026-11-06 | Accepted. Supersedes 0035 and 0012 in part. Superseded in part by 0050 |
| [0044](0044-pr-plans-run-through-dflook-with-read-only-tokens.md) | PR plans run through `dflook/terraform-plan`, with read-only tokens | 2026-11-07 | Accepted. Supersedes 0016, and 0018 in part. Superseded in part by 0045 and 0047 |
| [0045](0045-merges-apply-through-dflook.md) | A merge applies the github stack through `dflook/terraform-apply`, only when the plan still matches the PR's comment | 2026-11-07 | Accepted. Supersedes 0044 in part. Superseded in part by 0047 and 0048 |
| [0046](0046-github-repos-take-the-shared-files-from-the-bot.md) | Each owner's `.github` repo gets the shared files from the repo module, committed by the bot past the PR rule | 2026-11-07 | Accepted. Superseded in part by 0049 |
| [0047](0047-pr-plans-use-the-applys-write-tokens.md) | PR plans use the same write tokens as the apply, because a read-only token can't see a repo's merge settings | 2026-11-07 | Accepted. Supersedes 0044 in part |
| [0048](0048-imports-apply-by-hand.md) | An import applies when TJ starts the apply by hand, because an import's plan never matches its comment | 2026-11-07 | Accepted. Supersedes 0045 in part |
| [0049](0049-shared-templates-and-own-security-policy.md) | Every repo uses the shared issue templates, and a repo may keep its own `SECURITY.md` | 2026-11-07 | Accepted. Supersedes 0041 and 0046 in part. Superseded in part by 0058 |
| [0050](0050-imports-bring-repos-up-to-the-standard.md) | An import brings a repo up to the module's standard in the same apply, and a repo file may set `has_discussions` | 2026-11-10 | Accepted. Supersedes 0043 in part |
| [0051](0051-org-settings-in-terraform.md) | Terraform manages each org's settings, the same on every org, with security on for its new repos and no drift report | 2026-11-10 | Accepted |
| [0052](0052-images-go-to-ghcr-pinned-by-digest.md) | The release module pushes to GHCR with the job's token, and deploys pin the digest | 2026-11-10 | Accepted |
| [0053](0053-release-only-from-mains-newest-commit.md) | The release module releases only from main's newest commit | 2026-11-11 | Accepted. Superseded in part by 0069 |
| [0054](0054-release-module-pushes-the-charts.md) | The release module pushes Helm charts after the tag and before the deploy bumps, and a chart module checks them on PRs | 2026-11-11 | Accepted. Superseded in part by 0067 |
| [0055](0055-one-shared-contributing-guide.md) | One shared `CONTRIBUTING.md` for every repo without its own, and a repo with its own process keeps its own | 2026-11-11 | Accepted. Supersedes 0038 and 0041 in part |
| [0056](0056-one-renovate-preset-for-every-repo.md) | One Renovate preset holds the dependency rules, and every repo extends it | 2026-11-11 | Accepted. Supersedes 0003 and 0021, and 0023 in part. Superseded in part by 0062 and 0068 |
| [0057](0057-sbom-stays-on-the-image.md) | An image's SBOM is the attestation BuildKit puts on it, and no release carries an SBOM file | 2026-11-11 | Accepted. Supersedes 0001 in part |
| [0058](0058-a-repo-may-add-its-own-issue-forms.md) | A repo that needs its own issue form keeps copies of the shared templates beside it | 2026-11-12 | Accepted. Supersedes 0049 in part |
| [0059](0059-pr-preview-module.md) | The pr-preview module builds each PR's preview image on `pull_request`, and Bluebird and hevy-garmin-sync both call it | 2026-11-13 | Accepted. Superseded in part by 0067 |
| [0060](0060-standard-tools-test-charts-and-images.md) | A chart's checks are helm-unittest suites and an image's a container-structure-test file, never shell | 2026-11-13 | Accepted |
| [0061](0061-private-repos-merge-updates-through-renovate.md) | A private repo's updates below a major merge themselves, through Renovate's own merge once every check passes | 2026-11-16 | Accepted. Supersedes 0039 in part |
| [0062](0062-riskiest-upstreams-wait-30-days.md) | The riskiest upstreams wait 30 days, and Terraform provider updates merge themselves like every other update | 2026-11-21 | Accepted. Supersedes 0042 and 0056 in part. Superseded in part by 0067 and 0070 |
| [0063](0063-dependabot-security-updates-stay-on.md) | Dependabot security updates stay on beside Renovate's vulnerability PRs, because only Dependabot fixes an indirect dependency | 2026-11-21 | Accepted. Superseded in part by 0068 |
| [0064](0064-cache-cleanup-module.md) | A cache-cleanup module deletes a PR's Actions caches when it closes, as a module of its own | 2026-11-21 | Accepted |
| [0065](0065-lighthouse-module.md) | A lighthouse module audits the PR's image with treosh/lighthouse-ci-action and the runner's own Chrome | 2026-11-21 | Accepted. Superseded in part by 0066 |
| [0066](0066-releases-attest-images-and-charts.md) | A release attests every image and chart it pushes, and docker-build takes the release's images list | 2026-11-21 | Accepted. Superseded in part by 0067 |
| [0067](0067-runner-tools-over-thin-actions.md) | A module uses the runner's own git, gh, docker and curl where a few lines do an upstream action's job | 2026-11-21 | Accepted. Supersedes 0020, and 0006, 0027, 0033, 0034, 0054, 0059, 0062 and 0066 in part. Superseded in part by 0070 |
| [0068](0068-dependabots-security-fixes-merge-themselves.md) | Dependabot's security fixes below a major merge themselves, through the auto-merge module | 2026-12-07 | Accepted. Supersedes 0056 and 0063 in part, reinstates 0029 |
| [0069](0069-release-reads-mains-head-again-before-the-tag.md) | The release module reads main's head again right before the tag | 2026-12-07 | Accepted. Supersedes 0053 in part |
| [0070](0070-docker-hub-images-come-through-mirror-gcr-io.md) | Every repo pulls its Docker Hub images through mirror.gcr.io, and no CI job logs in to Docker Hub | 2026-12-16 | Accepted. Supersedes 0062 and 0067 in part |
