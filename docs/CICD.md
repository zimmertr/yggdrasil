# CI/CD

How a change gets from a PR to main, and later to every consuming repo. #2 adds the checks one PR at a time, and this page grows with each.

## From PR to main

```mermaid
flowchart LR
  branch["branch off main"] --> pr["draft PR"]
  pr --> checks["required checks"]
  checks --> merge["squash merge<br/>PR title becomes the commit"]
  merge --> release["release, when a module path changed"]
```

- Every change reaches main through a PR. The repo allows squash merges only, with the PR title as the commit title and the PR body as the message.
- The PR title is `type(scope): summary`, with a type from `actions/version/version.sh`: `feat` releases a minor, a `!` before the colon a major (a change that breaks a caller), and every other type a patch. The `PR Title` job refuses any other title. Records: [0004](architectural-decision-records/0004-one-version-for-every-module.md), [0067](architectural-decision-records/0067-runner-tools-over-thin-actions.md)
- `ci-release.yml` releases yggdrasil through its own release module. On a PR it runs in dry run, and the `Release / Version` job says what the merge will release, or that it releases nothing. On main it tags the merge commit `vX.Y.Z` and publishes an immutable GitHub release with notes from the merged PR titles. A merge that touches no module path gives back a version already tagged, and releases nothing; so does a run for a commit main has moved past, whether main moved before the run started or while it built. Records: [0027](architectural-decision-records/0027-release-module.md), [0053](architectural-decision-records/0053-release-only-from-mains-newest-commit.md), [0069](architectural-decision-records/0069-release-reads-mains-head-again-before-the-tag.md)
- `terraform-github.yml` applies the github stack when a merge touches `terraform/`, `repos/` or `orgs/`. Its `Apply github` job plans again on main with write tokens, and applies only when that plan matches the merged PR's plan comment; otherwise it fails and changes nothing. Applies run one at a time and are never cancelled. Record: [0045](architectural-decision-records/0045-merges-apply-through-dflook.md) An import's apply always refuses, because the imported repo's `etag` differs between the two plans. TJ then starts `terraform-github` by hand from the Actions tab, on main, and it applies main's plan without the comment check. Record: [0048](architectural-decision-records/0048-imports-apply-by-hand.md)
- `cache-cleanup.yml` deletes a PR's Actions caches when it closes, merged or not, so they don't crowd main's out of the 10 GB budget. It is the cache-cleanup module, run on this repo. Record: [0064](architectural-decision-records/0064-cache-cleanup-module.md)
- `scorecard.yml` runs OpenSSF Scorecard on every push to main and weekly, and its findings land in the Security tab. It is the scorecard module, run on this repo.
- `terraform-cloudflare.yml` does the same for the cloudflare stack when a merge touches `terraform/cloudflare/`, in its `Apply cloudflare` job, with the `CLOUDFLARE_API_TOKEN` secret. Started by hand from main, it applies main's plan as it is.

## PR checks

Every job runs in the same pinned container a local `make` run uses. Record: [0018](architectural-decision-records/0018-checks-run-through-make-in-pinned-containers.md)

| Workflow | Job | Runs | Fails on |
|---|---|---|---|
| `checks.yml` | `Lint / actionlint` | The lint module on this repo, from this PR's copy: actionlint, with shellcheck on every `run:`. Record: [0037](architectural-decision-records/0037-lint-module.md) | Any finding in `.github/workflows/` |
| `checks.yml` | `Lint / zizmor` | The lint module: zizmor's pedantic audits, online with the job's read-only token, findings as PR annotations | Any finding: an unpinned action or a version comment that is missing or wrong, `${{ }}` inside `run:`, a checkout that keeps credentials, `pull_request_target`, broad permissions and the rest |
| `checks.yml` | `Lint / semgrep` | The lint module: Semgrep's registry rule `dockerfile-source-not-pinned` | A Dockerfile `FROM` with a tag but no `@sha256:` digest, outside test folders |
| `checks.yml` | `Lint / shellcheck` | The lint module: shellcheck over every script file, the `.sh` files under `actions/` | Any finding |
| `checks.yml` | `Lint / ansible-lint` | The lint module: ansible-lint, in a repo that has Ansible. This repo has none, so it shows that the image runs and that such a repo passes | Any finding |
| `checks.yml` | `Lint / docs` | The lint module: lychee over every relative link and heading anchor, and a grep for em dashes | A broken link or anchor, or an em dash |
| `checks.yml` | `Terraform / fmt` | The terraform module on this repo, from this PR's copy: `terraform fmt -recursive -check`. Record: [0042](architectural-decision-records/0042-terraform-module.md) | A file `terraform fmt` would change |
| `checks.yml` | `Terraform / validate` | The terraform module: `terraform validate` in each folder `checks.yml` lists | Invalid Terraform |
| `checks.yml` | `Terraform / test` | The terraform module: `terraform test` with mock providers, in each listed folder | A failing test |
| `checks.yml` | `Terraform / tflint` | The terraform module: tflint's bundled recommended rules | Any finding, such as an unused variable |
| `checks.yml` | `Terraform / trivy` | The terraform module: Trivy's misconfiguration scan of each listed folder, with `defaults/trivy.yaml` | Any finding |
| `checks.yml` | `Dependency Review / Dependency Review` | The dependency-review module on this repo, from this PR's copy. Not required until #133 step 10 | A new dependency with a known High or Critical vulnerability |
| `checks.yml` | `Bats` | `make bats`: the bats tests of `actions/version/version.sh` and `actions/open-pr/open-pr.sh`, in `tests/bats/`. Record: [0067](architectural-decision-records/0067-runner-tools-over-thin-actions.md) | A failing test |
| `scorecard.yml` | `Scorecard` | The scorecard module on this repo. Only on PRs that change it, so it isn't required | Scorecard or the SARIF upload failing. A low score doesn't fail it |
| `pr-title.yml` | `PR Title` | `actions/pr-title` on the title, on every edit and push | A title that isn't `type(scope): summary` with a type from `actions/version/version.sh`. Record: [0067](architectural-decision-records/0067-runner-tools-over-thin-actions.md) |
| `ci-docker-build.yml` | `Docker Build Test / Docker Build` | The docker-build module on `tests/docker-build/`, in one call and again as a `build` call and a `check` call. Only on PRs that touch the module, its test or `defaults/trivy.yaml`, so it isn't required | Any failure of the module |
| `ci-lighthouse.yml` | `Lighthouse Test / Lighthouse` | The docker-build module on `tests/lighthouse/`, a static page, then the lighthouse module on its image. Only on PRs that touch either module or the test, so it isn't required. Record: [0065](architectural-decision-records/0065-lighthouse-module.md) | Any failure of either module, or an assertion in `tests/lighthouse/lighthouserc.json` |
| `ci-chart.yml` | `Chart Test / Chart` | The chart module on `tests/chart/`. Only on PRs that touch the module or its test, so it isn't required. Record: [0054](architectural-decision-records/0054-release-module-pushes-the-charts.md) | Any failure of the module |
| `terraform-github.yml` | `Plan github` | `dflook/terraform-plan` on the github stack, with write tokens from `zimmertr-yggdrasil-bot`, one per owner, the same as the apply's: a read-only token can't see a repo's merge settings. Posts the plan as one PR comment that each run updates. Only on PRs from this repo's own branches, Dependabot's included, that touch `terraform/`, `repos/` or `orgs/`, so it isn't required. Records: [0044](architectural-decision-records/0044-pr-plans-run-through-dflook-with-read-only-tokens.md), [0047](architectural-decision-records/0047-pr-plans-use-the-applys-write-tokens.md) | A plan that errors, such as a precondition refusing an unknown key. A plan with changes passes: TJ reads it before merging |
| `terraform-cloudflare.yml` | `Plan cloudflare` | `dflook/terraform-plan` on the cloudflare stack, with `CLOUDFLARE_API_TOKEN`, as one PR comment that each run updates. Only on PRs from this repo's own branches, Dependabot's included, that touch `terraform/cloudflare/`, so it isn't required | A plan that errors. A plan with changes passes: TJ reads it before merging |
| `ci-release.yml` | `Release / Version` | The release module in dry run: `actions/version` on the squash commit this PR will make | The version script failing |
| `ci-release.yml` | `Release / Build & Push (zimmertr/yggdrasil-test)` | The same dry run building `tests/docker-build/` for `linux/amd64` and `linux/arm64`, pushing nothing | A build that fails |
| `ci-release.yml` | `Release / Push Chart (tests/chart)` | The same dry run packaging `tests/chart/` at the version, pushing nothing | A chart that doesn't package |

Branch protection requires the six `Lint /` checks, the five `Terraform /` checks, `Bats`, `PR Title` and `Release / Version`. A check joins it only after it has reported once, because a required check that never reports blocks every PR. Renaming one of these jobs means updating protection in the same PR. CodeQL's default setup scans the workflows too.

## Renovate

`.github/renovate.json` extends the shared preset, `defaults/renovate.json` ([CONFIGURATION.md](CONFIGURATION.md#shared-defaults)). Renovate updates the pinned actions, the providers each stack pins and the tool images in `compose.yml`, each version waiting seven days after its release, or 30 for the upstreams that hold a write token or have one maintainer. Security updates skip the wait, and so does an image whose registry gives no publish date. Titles are `chore(deps): ...` or `fix(deps): ...`, a patch. Records: [0056](architectural-decision-records/0056-one-renovate-preset-for-every-repo.md), [0062](architectural-decision-records/0062-riskiest-upstreams-wait-30-days.md)

Renovate arms squash auto-merge on everything below a major, Terraform providers included. A provider bump's PR plans like any other, and its merge applies the stack. Majors wait for TJ. Record: [0062](architectural-decision-records/0062-riskiest-upstreams-wait-30-days.md)

## Secrets

| Secret | Kind | Holds | Used by |
|---|---|---|---|
| `YGGDRASIL_BOT_PRIVATE_KEY` | Dependabot | The App's private key, set by TJ | `terraform-github.yml` on Dependabot's PRs, which are now only its security updates |
| `TF_API_TOKEN` | Dependabot | The same HCP Terraform team token, set by TJ on 2026-11-07 | `terraform-github.yml` and `terraform-cloudflare.yml` on Dependabot's PRs, so a provider bump shows its plan |
| `YGGDRASIL_BOT_PRIVATE_KEY` | Actions | The same key, set by TJ on 2026-11-06 | `terraform-github.yml`, for the plan and the apply |
| `TF_API_TOKEN` | Actions | The HCP Terraform team token for `Yggdrasil-Org`, set by TJ on 2026-11-06 | `terraform-github.yml` and `terraform-cloudflare.yml`, for the plan and the apply |
| `CLOUDFLARE_API_TOKEN` | Actions and Dependabot | A Cloudflare API token with Tunnel Edit, Account API Tokens Edit, Zone Read and DNS Edit, the same one as in TJ's `~/.claude/secrets.json`, set on 2026-11-10 with TJ's okay (#10) | `terraform-cloudflare.yml`, for the plan and the apply |

The key and the HCP token are each stored twice because a run Dependabot starts can't read Actions secrets, and other runs can't read Dependabot's. There are no GitHub environments: plan and apply hold the same key, so an environment that locks apply to main would guard nothing the plan doesn't already hold (TJ, 2026-11-06, #8). The plan uses the same write tokens as the apply, since a read-only token can't see a repo's merge settings. Record: [0047](architectural-decision-records/0047-pr-plans-use-the-applys-write-tokens.md) The workflow names the App by its public client ID, so `YGGDRASIL_BOT_APP_ID`, which held the App ID, was deleted on 2026-11-05 with TJ's okay. yggdrasil has no `AUTO_MERGE_PAT`: Renovate arms auto-merge on its own PRs. Record: [0007](architectural-decision-records/0007-one-bot-identity.md)

Never print, log or paste a secret's value. #12 inventories every secret across TJ's repos and services.
