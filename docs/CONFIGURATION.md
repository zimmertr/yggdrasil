# Configuration

Every setting yggdrasil depends on, and where each is set. Its secrets are listed in [CICD.md](CICD.md#secrets).

## Module inputs

A caller passes all of its configuration as inputs. Record: [0002](architectural-decision-records/0002-callers-bring-their-own-config.md)

### `release.yml`

Works out the next version, builds and pushes the caller's images under it and scans each, then tags the commit and publishes the GitHub release once every scan passes, then pushes the caller's Helm charts under the same version, then opens a PR in each deploy repo that points it at the release. Records: [0027](architectural-decision-records/0027-release-module.md), [0032](architectural-decision-records/0032-release-module-builds-the-images.md), [0033](architectural-decision-records/0033-release-module-bumps-deploys-with-yq.md), [0034](architectural-decision-records/0034-community-actions-over-shell.md), [0052](architectural-decision-records/0052-images-go-to-ghcr-pinned-by-digest.md), [0054](architectural-decision-records/0054-release-module-pushes-the-charts.md), [0066](architectural-decision-records/0066-releases-attest-images-and-charts.md), [0067](architectural-decision-records/0067-runner-tools-over-thin-actions.md)

| Input | Default | Does |
|---|---|---|
| `environment` | `''` | The GitHub environment the `Tag and Release` job runs in, for its protection rules. Empty runs it in none |
| `dry-run` | `false` | Works out the version and says it in the job summary, builds every image without pushing it, and packages every chart without pushing it. Scans, tags and releases nothing. On a PR, the version is the one the squash merge will get |
| `images` | `[]` | A JSON list, one entry per image: `{"image": "zimmertr/bluebird", "context": ".", "file": "fill/Dockerfile", "platforms": "linux/amd64,linux/arm64", "cache": true}`. Each is pushed to `ghcr.io/<image>`, lowercased. Only `image` is required. `context` defaults to the repo root, `file` (a path from the repo root) to the context's `Dockerfile`, `platforms` to `linux/amd64`, `cache` to `false`. The `docker-build` module takes the same list, so a caller can define it once; a `structure-test` field is read only there |
| `charts` | `[]` | A JSON list, one entry per Helm chart: `{"chart": "charts/hevy-garmin-sync-helm", "image": "ghcr.io/zimmertr/hevy-garmin-sync", "digest-set": ".image.digest"}`. Each is packaged at the version and pushed to `oci://ghcr.io/<owner>`, lowercased, under the name in its `Chart.yaml`. Only `chart`, the chart's folder, is required. `image` and `digest-set` go together, for a chart that ships the app the same release built: the chart's `appVersion` becomes the version, and the digest of `image` (its full name) at the release is written into the chart's `values.yaml` at the `yq` path `digest-set`. Without them the chart keeps its `Chart.yaml`'s `appVersion` |
| `deploys` | `[]` | A JSON list, one entry per file to point at the release: `{"repo": "zimmertr/bluebird-helm", "file": "charts/bluebird/Chart.yaml", "set": ".appVersion", "branch": "chore/bump-appversion", "title": "chore(release): bump chart appVersion"}`. `set` is a `yq` path; for a kustomization, `(.images[] \| select(.name == "zimmertr/personal-website")).newTag`, its quotes escaped inside the JSON. The PR title is `title` plus ` to X.Y.Z`. `image` and `digest-set` are optional: with them, the PR also writes the digest of `image` (its full name, such as `ghcr.io/zimmertr/personal-website`) at the release, at the `yq` path `digest-set`, such as `(.images[] \| select(.name == "ghcr.io/zimmertr/personal-website")).digest`. Every other field is required |
| `paths` | `''` | Only a merge that touches one of these paths releases, space separated, such as `src Dockerfile`. A merge that touches none gives back the last version, so nothing releases. Empty, every merge releases |

| Secret | Does |
|---|---|
| `deploy-token` | A token with contents and pull-requests write on every `deploys` repo, such as the caller's `GH_PAT`. Needed when `deploys` isn't empty |

- The caller runs it on every push to main. It grants `contents: write`, `packages: write`, `attestations: write` and `id-token: write`, and sets a `concurrency` group so releases run one at a time. GitHub refuses the run if any is missing, even in a dry run. A dry run on PRs is optional: it previews the version, but it also builds every image on every platform and packages every chart.
- The next version is the last `v*` tag, bumped once by the biggest bump among the commit titles since it: `feat` a minor, `!` before the colon a major, and any other title a patch. The first release is v0.1.0. A `trivy.yaml` at the caller's root is used; without one, the module reads `defaults/trivy.yaml`.
- Every image is built with `APP_VERSION`, `APP_COMMIT` and `APP_BUILT_AT` as build arguments and the OCI version, revision and source labels, tagged with the version only, with an SBOM and `provenance: mode=max`. The SBOM is BuildKit's SPDX attestation, one per platform, read with `docker buildx imagetools inspect <image>:<version> --format '{{ json .SBOM }}'`. The GitHub release carries no SBOM file (record 0057).
- The tag is `ghcr.io/<image>`, lowercased, at the version. The OCI labels are the title, description, URL, source, version, created time, revision and license, from the repo. Only a version with no git tag yet is built, so a re-run of a released version builds nothing. Each scan reads the image by its version tag.
- A run for a commit that main has moved past releases nothing: no image, tag, release or deploy PR. The run from main's newest commit releases its change (record 0053). Main's head is read twice: in `Version`, and again in `Tag and Release` right before the tag, because a merge can land while the images build and scan. When the second read finds that main has moved, the job passes with the same "Releases nothing" line, and no tag, chart or deploy PR follows. The image is already pushed at that version and stays in GHCR, and the next run's push replaces it when it lands on the same version (record 0069).
- GHCR has no immutable tags. A deploy that sets `digest-set` runs the digest it was given, even if someone moves the tag by hand.
- A new package from a public repo starts public, and links to the repo that pushed it.
- A fixable Critical or High on any image or platform stops the tag and release. The image stays pushed; the fix is the next release.
- A chart is pushed after the tag, by official Helm, which `actions/setup-helm` downloads and checks against the checksum Helm publishes, with `--dependency-update`, which fetches its dependencies from the repositories its `Chart.yaml` names. A version already in GHCR is never pushed again, because Argo CD pins a chart by version and GHCR would replace it. A deploy for a chart sets its version: `(.helmCharts[] \| select(.name == "hevy-garmin-sync-helm")).version`.
- Every pushed image and chart gets GitHub's signed SLSA build provenance from `actions/attest`, naming the index or chart digest. GitHub keeps it, and it is also pushed to GHCR beside the artifact, for a cluster's admission policy to read. A dry run attests nothing. A private repo on GitHub Free can't attest ([DATA.md](DATA.md#github)).
- To check that an image or chart came from a release here, verify it with the GitHub CLI. `--owner` is the account or org that owns the repo, and `--signer-workflow` refuses anything not signed by this module:

  ```sh
  gh attestation verify oci://ghcr.io/zimmertr/bluebird:1.2.3 \
    --owner zimmertr \
    --signer-workflow zimmertr/yggdrasil/.github/workflows/release.yml
  ```

  A chart takes the same command with its OCI path, such as `oci://ghcr.io/zimmertr/hevy-garmin-sync-helm:1.2.3`.
- When a chart's push fails, "Re-run failed jobs" finishes the release, while it is still main's newest commit. "Re-run all jobs" finds the tag and pushes nothing.
- After the release and the charts, `actions/open-pr` gives each deploy file one PR on its fixed `branch`, rebuilt off the repo's default branch each release, and squash auto-merge is armed (or a plain squash merge when the checks are already green). A PR still open from an earlier release is moved to the newest.
- After the push, the job checks whether the deploy repo's main has moved since its checkout, as it does when the previous release's bump merges in between and leaves this PR conflicting. If it has, the job builds the bump again on the new main and pushes it to the same PR. If main moves again during that, the job fails.
- A `set` path that matches nothing fails the job.
- To finish an old release that failed, release again from main. "Re-run failed jobs" on it skips every job that already passed, and once its tag is made nothing reads main's head again, so its deploy PR could point the deploy back at an older version.
- `yq` drops a file's blank lines the first time it edits it. Comments stay.
- The caller sees `<caller job> / Version`, `/ Build & Push (<image>)`, `/ Scan Pushed Image (<image>, <platform>)`, `/ Tag and Release`, `/ Push Chart (<chart>)` and `/ Deploy Bump (<repo>)`.

### `pr-title.yml`

Fails a PR whose title isn't `type(scope): summary` with a type from `actions/version/version.sh`, the list the release bumps by, so every merge releases the bump its title says. No inputs. Records: [0028](architectural-decision-records/0028-pr-title-module-is-yggdrasils-own-check.md), [0067](architectural-decision-records/0067-runner-tools-over-thin-actions.md)

- The caller runs it from `pull_request` with `types: [opened, edited, reopened, synchronize]`, so a title edit reruns it, and grants `pull-requests: read`.
- The caller sees the check `<caller job> / PR Title`.

### `lint.yml`

actionlint, with shellcheck on every `run:`; zizmor's pedantic audits over the caller's workflows, actions and `dependabot.yml`; Semgrep's registry rule that a Dockerfile `FROM` with a tag carries a digest too; shellcheck over every script file; ansible-lint in a repo that has Ansible; and a docs check of the caller's Markdown. All six run in the images `compose.yml` pins, read at the commit the caller pinned, so a new tool version reaches a caller with its next pin bump. No inputs. Record: [0037](architectural-decision-records/0037-lint-module.md)

- The caller runs it on `pull_request` and grants `contents: read`.
- zizmor gets the job's read-only token, which turns on its online audits, including a version comment that doesn't match its SHA.
- Semgrep fetches its rule from semgrep.dev on each run, and skips test folders, as its default ignores do. A repo with no Dockerfile passes.
- The rule passes a `FROM` with no tag at all (`FROM python`), as well as `FROM <stage>` and `FROM scratch`. For an image that ships, the `docker-build` module's hadolint refuses the missing tag (DL3006), and the rule then wants the digest. A Dockerfile no `docker-build` call builds has only the rule.
- shellcheck reads every `*.sh` and `*.bash`, and every executable whose shebang names `sh`, `bash`, `dash` or `ksh`, outside `.git`, `node_modules` and `.terraform`. shellcheck can't read zsh, so a zsh script isn't checked. A repo with no script passes. The search is `compose.yml`'s `shellcheck` service.
- ansible-lint runs only in a repo that has a role (a `tasks/main.yml` or `tasks/main.yaml` in any folder but `.git`, `node_modules` and `.terraform`) or an ansible-lint config file (`.ansible-lint`, or `.config/ansible-lint.yml`). Any other repo passes with nothing linted, because ansible-lint would otherwise report on its workflows and manifests. A repo with playbooks and no role adds a config file to be linted. The search is `compose.yml`'s `ansible-lint` service.
- Where it runs, ansible-lint checks every YAML file in the repo, the workflows included, and reads the caller's own config file for the rules, `exclude_paths` and the rest.
- ansible-lint runs with `--offline`, so it installs nothing from a `requirements.yml`. The image holds ansible-core and the `ansible.netcommon`, `ansible.posix`, `ansible.scm` and `ansible.utils` collections. A module from any other collection fails as `syntax-check[unknown-module]` until the caller lists it under `mock_modules` in its config.
- The docs check runs lychee offline over `README.md` and every `*.md`, so it fails a broken relative link or heading anchor but never a web link, and greps every `*.md` for an em dash.
- A finding is fixed, or silenced with its reason: an inline `# zizmor: ignore[<audit>]`, the caller's own `zizmor.yml`, a `# nosemgrep` comment, a `# shellcheck disable=SCxxxx` directive, a `# noqa: <rule>` comment or the caller's own `.ansible-lint`, or a `.lycheeignore` line.
- The caller sees `<caller job> / actionlint`, `/ zizmor`, `/ semgrep`, `/ shellcheck`, `/ ansible-lint` and `/ docs`.

### `terraform.yml`

`terraform fmt` and tflint over the whole repo, and `terraform validate`, `terraform test` and Trivy's misconfiguration scan in each folder the caller lists. All five run in the images `compose.yml` pins, read at the commit the caller pinned. Record: [0042](architectural-decision-records/0042-terraform-module.md)

| Input | Does |
|---|---|
| `directories` | Required. The Terraform folders to validate, test and scan, separated by spaces: each stack, and each module a stack calls. Trivy run from the repo root never reaches a module a stack calls with data from files, so a module is listed too |

- The caller runs it on `pull_request` and grants `contents: read`.
- `init` runs with `-backend=false` and tests use mock providers, so no job reads state or needs a credential.
- tflint uses its bundled recommended rules, and Trivy `defaults/trivy.yaml`. Neither reads a file of the caller's own yet: no caller has one. Trivy scans Terraform only, and fails on any finding the file doesn't silence.
- The caller sees `<caller job> / fmt`, `/ validate`, `/ test`, `/ tflint` and `/ trivy`.

### `docker-build.yml`

On a PR, for each image in the list, one matrix job: hadolint, then the `linux/amd64` image built and loaded but not pushed, scanned by Trivy (fixable only), a sticky scan comment, its container-structure-test file, and a failure on any fixable Critical or High. Records: [0030](architectural-decision-records/0030-docker-build-module.md), [0060](architectural-decision-records/0060-standard-tools-test-charts-and-images.md), [0066](architectural-decision-records/0066-releases-attest-images-and-charts.md)

| Input | Default | Does |
|---|---|---|
| `images` | none, required | The release module's `images` list, such as `[{"image": "zimmertr/trailhead-web", "file": "web/Dockerfile", "structure-test": "web/structure-test.yaml"}]`. It reads `image`, `context`, `file` and `cache` as the release does, and `structure-test`, a [container-structure-test](https://github.com/GoogleContainerTools/container-structure-test) file from the repo root, run against that image: commands and their output, files, metadata. `platforms` is ignored, since a PR builds `linux/amd64` only |
| `build-args` | `''` | Build arguments for every image, one `KEY=value` per line |
| `upload-image` | `false` | Saves each image as the artifact `<name>-image`, holding `<name>-image.tar`, for later jobs to `docker load`. `<name>` is the image's last path segment, lowercased: `trailhead-web` for `zimmertr/trailhead-web`. Loaded, the image is `<name>:pr-scan` |
| `phase` | `all` | `all` does everything in one job. `build` stops after the lint, the build and the upload, and needs `upload-image: true`. `check` loads that artifact and runs the scan, the comment, the structure test and the gate |

- The caller runs it on `pull_request` and grants `contents: read` and `pull-requests: write`.
- A caller with jobs that load the image can call the module twice with the same `images`: `phase: build`, then `phase: check` in a job with `needs:` on the first. The other jobs `needs:` the first call too, so they start at the upload and run beside the checks. `needs:` on a single `all` call waits for the scan.
- A `trivy.yaml` at the caller's root is used. Without one, the module reads `defaults/trivy.yaml`.
- `actions/sticky-comment` keeps one scan comment per image per PR (header `image-scan-<name>`). Dependabot's PRs get the step summary instead, since their token is read-only.
- container-structure-test can't run a container read-only or with no network, or wait on a running process. A check that needs one goes to TJ before any shell is written for it.
- The caller sees `<caller job> / Docker Build (<image>)`, one check per image, and `<caller job> / Image Check (<image>)` from a `check` call. The gate is in the second, so a caller that splits the module requires both.

### `chart.yml`

On a PR: the chart's dependencies fetched, `helm lint`, a render with the chart's defaults, then the chart's [helm-unittest](https://github.com/helm-unittest/helm-unittest) suites: every `*_test.yaml` under its `tests/` folder. The release module pushes the chart. Records: [0054](architectural-decision-records/0054-release-module-pushes-the-charts.md), [0060](architectural-decision-records/0060-standard-tools-test-charts-and-images.md)

| Input | Default | Does |
|---|---|---|
| `chart` | | Required. The chart's folder, from the repo root |

- The caller runs it on `pull_request` and grants `contents: read`.
- Helm is the version `actions/setup-helm` pins, the one the release module packages with; helm-unittest runs from its own image at Helm 4.3.0, the newest it ships, and Renovate moves it. `helm dependency update` reads the repositories the chart's `Chart.yaml` names, so no `helm repo add` is needed.
- The caller sees `<caller job> / Chart`.

### `image-scan.yml`

Scans each image's `linux/amd64` half at the caller's latest GitHub release, fixable only, sends the findings to the Security tab, and fails only on a fixable Critical or High. Record: [0031](architectural-decision-records/0031-image-scan-module.md)

| Input | Does |
|---|---|
| `images` | Required. A JSON list, one entry per image: `{"image": "ghcr.io/zimmertr/bluebird", "category": "trivy-released-image", "remedy": "..."}`, the full reference. `category` names the Security tab's alert set; keep it the same to keep the history. `remedy` is optional words for the failure message |

- The caller runs it on a `schedule` and `workflow_dispatch`, and grants `contents: read` and `security-events: write`.
- A `trivy.yaml` at the caller's root is used. Without one, the module reads `defaults/trivy.yaml`.
- The caller sees `<caller job> / Scan released image (<image>)` for each image.

### `pr-preview.yml`

On a PR from the repo's own branches: the PR's head built for `linux/amd64` and pushed as `<image>:pr-<N>-<head sha>`, the tag an Argo CD pull request generator looks for. On the owner's PRs, the `create pr container` label and one comment naming the preview's address. Record: [0059](architectural-decision-records/0059-pr-preview-module.md)

| Input | Does |
|---|---|
| `image` | Required. The image without a tag, such as `ghcr.io/zimmertr/bluebird-pr` |
| `url` | Required. The preview's address, for the comment, such as `http://pr-12.ganymede.sol.milkyway` |
| `title` | Required. The comment's heading |

- The caller runs it on `pull_request` with types `opened`, `synchronize` and `reopened`, and grants `contents: read`, `packages: write` and `pull-requests: write`. Never `pull_request_target` (record [0010](architectural-decision-records/0010-safe-in-public.md)).
- A fork's PR is skipped. Any other author's PR, such as Renovate's, gets the image but no label or comment, so no preview starts until someone adds the label.
- A tag already in GHCR is not rebuilt, so a re-run keeps the digest Argo CD runs.
- The build arguments are the release module's: `APP_VERSION` is `pr-<N>`, `APP_COMMIT` the head commit, `APP_BUILT_AT` the build time.
- The layer cache is scoped per PR, with the default scope read as a warm start.
- The caller sees `<caller job> / Preview Image`.

### `dependency-review.yml`

GitHub's dependency review on each PR, through `actions/dependency-review-action`. It reads the dependency graph's diff between the PR's base and head, and fails when the PR adds a package version with a known High or Critical vulnerability. No license policy. No inputs.

- The caller runs it on `pull_request` and grants `contents: read`. It needs no checkout.
- GitHub Free runs it only on a public repo. A private repo needs GitHub Code Security, so a private repo doesn't call it ([DATA.md](DATA.md#github)).
- A Moderate or Low vulnerability shows in the job's summary without failing it.
- The caller sees `<caller job> / Dependency Review`.

### `scorecard.yml`

OpenSSF Scorecard, through `ossf/scorecard-action`: it scores the repo against its supply-chain checks, such as pinned dependencies, token permissions, branch protection and dangerous workflow patterns, and uploads the findings to the Security tab as code scanning alerts under the category `scorecard`. No badge, so nothing is published to scorecard.dev. No inputs.

- The caller runs it on a `schedule` and on `push` to main, and grants `contents: read` and `security-events: write`.
- GitHub Free runs it only on a public repo. A private repo needs Advanced Security, so a private repo doesn't call it ([DATA.md](DATA.md#github)).
- It runs with the job's token, which can't read the repo's rulesets, so the Branch-Protection check can't score them.
- The caller sees `<caller job> / Scorecard`.

### `lighthouse.yml`

Lighthouse CI against an image the `docker-build` module built for the PR. It loads the image's `<name>-image` artifact, runs it as `<name>:pr-scan` with the port published on localhost, waits for the health path, and runs `treosh/lighthouse-ci-action` with the caller's config. Record: [0065](architectural-decision-records/0065-lighthouse-module.md)

| Input | Default | Does |
|---|---|---|
| `image` | none, required | The image to audit, as the `docker-build` list names it, such as `zimmertr/trailhead-web` |
| `config` | none, required | The Lighthouse CI config, from the repo root, such as `.github/lighthouserc.js`. It names the URLs on `http://localhost:<port>/` and holds the assertions |
| `port` | none, required | The port the image listens on, published on the same port of the runner |
| `health-path` | `/` | A path that answers 2xx once the app is up. curl retries it for up to 30 seconds before the audit |

- The caller's `docker-build` job sets `upload-image: true`, and the lighthouse job `needs:` it and grants `contents: read`.
- Lighthouse runs with the runner's own Chrome, which Lighthouse CI advises over its Docker image, because a container makes timings noisier. So there is no `make` target for it.
- Every run's reports are uploaded as the run's artifacts. Nothing leaves GitHub.
- The caller sees `<caller job> / Lighthouse`.

### `cache-cleanup.yml`

When a PR closes, merged or not, deletes every Actions cache on its ref, `refs/pull/<number>/merge`, with `gh cache delete --all --ref`. GitHub would keep them until seven days unread or until the repo passed its 10 GB budget, and then evict the oldest read first, which can be main's layer cache. No inputs. Record: [0064](architectural-decision-records/0064-cache-cleanup-module.md)

- The caller runs it on `pull_request` with `types: [closed]`, and grants `actions: write`.
- A repo with no caches on the ref passes.
- The caller sees `<caller job> / Delete caches`.

### `auto-merge.yml`

Arms squash auto-merge on a patch or minor update Dependabot opens, which since the move to Renovate is a security fix, most often for an indirect dependency. A major waits. No inputs. Records: [0029](architectural-decision-records/0029-auto-merge-module-takes-the-callers-token.md), [0068](architectural-decision-records/0068-dependabots-security-fixes-merge-themselves.md)

| Secret | Does |
|---|---|
| `merge-token` | Required. A token that can merge PRs in the caller's repo. Store it as a Dependabot secret: a run Dependabot starts can't read Actions secrets |

- The caller runs it on `pull_request` and grants `pull-requests: read`.
- A PR whose checks are already green merges at once.
- The caller sees `<caller job> / Auto-merge patch and minor updates`, skipped on any PR Dependabot didn't open.

## Actions

The shell a module and another repo both need, as composite actions. A module calls one as `uses: $/actions/<name>`, at its own commit. Any other repo pins it like a module, `uses: zimmertr/yggdrasil/actions/<name>@<sha> # vX.Y.Z`, and Renovate moves it with the modules. Record: [0067](architectural-decision-records/0067-runner-tools-over-thin-actions.md)

| Action | Inputs | Does |
|---|---|---|
| `open-pr` | `token`, `branch`, `title` and `paths` required; `repo` (default the job's own) and `body` | Commits `paths` (one per line) on `branch`, fresh off the checked-out branch, force-pushes it, and opens a PR, or updates the open one. Outputs `operation` (`created`, `updated` or `none`) and `number`. `token` must not be the job's own: a PR it opens starts no workflows, so its required checks never report |
| `sticky-comment` | `header` required; `path` or `message` | Posts a comment on the PR, then edits that same comment on later runs. It edits a comment `marocchino/sticky-pull-request-comment` posted under the same header too. The job grants `pull-requests: write` |
| `setup-helm` | none | Installs the Helm version it pins, after checking Helm's published checksum |
| `version` | `paths` | Outputs `version`, the release module's next version. Needs a checkout with every commit and tag |
| `pr-title` | none | The `pr-title.yml` module's check. The job grants `pull-requests: read` |

## An example caller

zimmertr/hevy-garmin-sync calls every module but `terraform.yml`, and is the example to copy. Its callers at `a80486f`: [`release.yml`](https://github.com/zimmertr/hevy-garmin-sync/blob/a80486fb804b15f3490f8a9caf1992c3574d5dcb/.github/workflows/release.yml) (an image, a chart that pins it, and the chart's deploy), [`pr.yml`](https://github.com/zimmertr/hevy-garmin-sync/blob/a80486fb804b15f3490f8a9caf1992c3574d5dcb/.github/workflows/pr.yml), [`pr-title.yml`](https://github.com/zimmertr/hevy-garmin-sync/blob/a80486fb804b15f3490f8a9caf1992c3574d5dcb/.github/workflows/pr-title.yml), [`lint.yml`](https://github.com/zimmertr/hevy-garmin-sync/blob/a80486fb804b15f3490f8a9caf1992c3574d5dcb/.github/workflows/lint.yml) and [`image-scan.yml`](https://github.com/zimmertr/hevy-garmin-sync/blob/a80486fb804b15f3490f8a9caf1992c3574d5dcb/.github/workflows/image-scan.yml). It keeps no `trivy.yaml`, so the default below applies.

- Pin every module to a release's commit SHA, with the version in a comment, so Renovate can move it. The shared preset below takes a yggdrasil release as soon as it ships (record [0056](architectural-decision-records/0056-one-renovate-preset-for-every-repo.md)).
- A caller job's `name` comes first in each check's name: `Docker Build / Docker Build (zimmertr/hevy-garmin-sync)`. Rename the required checks in the same step as the switch.
- Don't give the `pr-title.yml` caller a `concurrency` group that cancels runs. Renovate never merges a PR whose head commit has a cancelled run ([DATA.md](DATA.md#github)).

## Shared defaults

A module reads these at the commit its caller pinned, by checking out `job.workflow_repository` at `job.workflow_sha`, and a caller can pass its own file instead. Records: [0006](architectural-decision-records/0006-shared-conventions-ship-as-defaults.md), [0022](architectural-decision-records/0022-modules-load-their-own-files-from-the-job-context.md)

| File | Sets |
|---|---|
| `defaults/trivy.yaml` | Skips pip's vendored SBOM, `**/pip/_vendor/bom.cdx.json`, which Trivy otherwise reads as installed packages at versions that aren't installed |

No module reads `defaults/renovate.json`. Renovate reads it from yggdrasil's main, for every repo whose `.github/renovate.json` extends `github>zimmertr/yggdrasil//defaults/renovate`, so a change applies on Renovate's next run with no bump PR. Record: [0056](architectural-decision-records/0056-one-renovate-preset-for-every-repo.md)

| The preset sets | To |
|---|---|
| `extends` | `config:recommended`, `helpers:pinGitHubActionDigests` and `:semanticCommits`, so titles are `chore(deps): ...` or `fix(deps): ...` |
| `minimumReleaseAge` | `7 days` for every update. `zimmertr/yggdrasil` has none. `30 days` for the upstreams that hold a write token or have one maintainer: `dflook/terraform-plan` and `/terraform-apply`, `aquasecurity/trivy-action`, `docker.io/aquasec/trivy` and `ghcr.io/aquasecurity/trivy`, `docker/build-push-action`, `docker.io/tonistiigi/binfmt`, `docker.io/dagandersen/argocd-diff-preview`, and the `Mastercard/restapi` and `integrations/github` providers. A GHCR image has no publish date, so Trivy's wait holds only on the Docker Hub image (record [0062](architectural-decision-records/0062-riskiest-upstreams-wait-30-days.md)) |
| `registryAliases` | `mirror.gcr.io` to `docker.io`: Renovate looks a mirrored image up on Docker Hub, as `docker.io/<name>`, so it gets Docker Hub's publish date and its wait holds. The file keeps the mirror's name. A rule names such an image as `docker.io/<name>` in `matchPackageNames`, or `mirror.gcr.io/<name>` in `matchDepNames` (record [0070](architectural-decision-records/0070-docker-hub-images-come-through-mirror-gcr-io.md)) |
| `minimumReleaseAgeBehaviour` | `timestamp-optional`: an update with no publish date doesn't wait. Renovate's default would hold it forever |
| `automerge` | On for `minor`, `patch`, `digest`, `pin` and `pinDigest`. A major waits for TJ. So does a minor of `python` (the image, or the version `actions/setup-python` installs), because Python's minors are its breaking releases |
| `rangeStrategy` | `update-lockfile` for Terraform, so a provider release inside the `.tf` range moves `.terraform.lock.hcl`. By default Renovate proposes only a release outside the range |
| `versioning` | For `docker.io/helmunittest/helm-unittest`, a regex: in `4.3.0-1.2.1` the plugin's major is the major and Helm's the compatibility, so Docker versioning's fixed suffix doesn't hide the plugin's releases (record [0060](architectural-decision-records/0060-standard-tools-test-charts-and-images.md)) |
| `customManagers` | A regex for a `Makefile`'s `NAME := image:tag@sha256:...` lines, so a Makefile's images move like any other. A pin without its digest isn't read (record [0060](architectural-decision-records/0060-standard-tools-test-charts-and-images.md)). A second for a workflow's or action's env var under a `# renovate: datasource=<datasource> depName=<package>` comment, such as `actions/setup-helm`'s `HELM_VERSION` (record [0067](architectural-decision-records/0067-runner-tools-over-thin-actions.md)) |

A repo adds its own `packageRules` after the `extends`, and they win over the preset's.

A private repo extends `github>zimmertr/yggdrasil//defaults/renovate-private` instead. It is the same preset plus `platformAutomerge: false`, so Renovate merges each PR itself once every check on its newest commit passes, because GitHub Free gives a private repo no required checks for GitHub's auto-merge to wait on. Record: [0061](architectural-decision-records/0061-private-repos-merge-updates-through-renovate.md)

## The App

`zimmertr-yggdrasil-bot`, checked with `gh api apps/zimmertr-yggdrasil-bot` on 2026-11-05. Record: [0007](architectural-decision-records/0007-one-bot-identity.md)

- **App ID**: 5636772. **Client ID**: `Iv23liwzT6dq3xtbxm5P`, which `actions/create-github-app-token` takes as `client-id`. Neither is a secret. Owned by `zimmertr`, installable on any account, no webhook.
- **Installed on**: `zimmertr` (all repositories), and the orgs Bluebird-Forecast, Fellfield-Game, GPX-Search, TJs-Kubernetes-Service and Lakebagger. TJ installs it on any new owner, because a token minted for one owner can't write to another.
- **Repository permissions**: Actions, Administration, Contents, Environments, Pull requests and Workflows (read and write); Metadata (read).
- **Organization permissions**: Administration (read and write); Members (read).
- **Logo**: [`docs/images/icon.png`](images/icon.png), with the badge background `#16344F`. The repo's social preview is [`docs/images/social-preview.png`](images/social-preview.png). The logo is drawn from the `.svg` beside it, and the preview from [`social-preview.html`](images/social-preview.html), in the layout every repo's preview uses. TJ uploads both by hand, the logo under the App's display information and the preview under the repo's settings.

A permission change takes effect on an owner only after that owner accepts it in its installation settings.

These permissions are the final list. In #3 they covered creating a repo from a template, every repo setting below, and merging a PR that edits workflows; nothing else was needed. Org settings were not exercised, so the org permissions stay as they are until #8 manages an org. [DATA.md](DATA.md#github) has the evidence.

## Terraform

The stacks use HCP Terraform org `Yggdrasil-Org` for state and locks, in local execution mode: plans and applies run in Actions, not on HCP. Record: [0008](architectural-decision-records/0008-terraform-plan-on-pr-apply-on-merge.md)

Each stack has its own workspace, created once by hand before its first plan: `dflook/terraform-plan` only selects a workspace, never creates one. The workspace's Terraform version is set to match `compose.yml`'s, because the plan and apply take theirs from it. Record: [0044](architectural-decision-records/0044-pr-plans-run-through-dflook-with-read-only-tokens.md)

| Workspace | Stack | Terraform version |
|---|---|---|
| `github` | `terraform/github` | 1.17.1, created 2026-11-07 with TJ's okay (#8 step 6.5) |
| `cloudflare` | `terraform/cloudflare`, moved from Kubernetes-Manifests with its state (#10) | 1.16.5 |

The cloudflare stack's hostnames are public by design. Its tunnel sends them to the Istio gateway on TJ's home network, whose addresses and LAN names are recorded only in the private zimmertr/homelab-ipam repo. A PR that adds or removes a hostname updates that record in the same sitting.

### An org's file

`orgs/<name>.yml`, one per org, named for its login. It holds only the profile and the billing email; every other org setting is the same on every org, in `terraform/modules/org/`. The defaults live in `terraform/github/orgs.tf`'s `local.org_defaults`. Record: [0051](architectural-decision-records/0051-org-settings-in-terraform.md)

| Key | Default | Does |
|---|---|---|
| `billing_email` | `tj@tjzimmerman.com` | The billing email. Public |
| `name` | none | The display name |
| `description`, `blog`, `email`, `location`, `company`, `twitter_username` | none | The rest of the profile |

The org module sets, on every org: the dependency graph, Dependabot alerts and security updates, secret scanning and push protection on for new repos, so a repo made by hand starts with them before its import; Advanced Security off (GitHub Free); and GitHub's defaults for the rest (members read by default, may create repos and Pages sites, may not fork private repos, no commit sign-off, projects on). A key not in the table fails the plan, and so does a file for an org the stack doesn't manage.

### A repo's file

`repos/<owner>/<name>.yml`, one per repo. The folder is the owner: `zimmertr` or one of the five orgs. A file holds only what differs from these defaults, which live in `terraform/github/main.tf`'s `local.defaults`. Record: [0043](architectural-decision-records/0043-repo-files-hold-no-security-settings.md)

| Key | Default | Does |
|---|---|---|
| `description` | `""` | The repo's description |
| `homepage_url` | none | The website shown beside it |
| `topics` | `[]` | Its topics |
| `visibility` | `public` | `public` or `private`. A private repo on GitHub Free gets no rulesets, secret scanning, CodeQL, private vulnerability reporting or auto-merge, so its `.github/renovate.json` extends the private preset ([Shared defaults](#shared-defaults)) |
| `archived` | `false` | Archives the repo. An archived repo is read-only, so only the repo itself stays managed |
| `is_template` | `false` | Marks the repo as a template |
| `has_discussions` | `false` | Turns Discussions on. Bluebird uses them |
| `required_checks` | `[]` | The checks main requires, by name, each pinned to GitHub Actions. A public repo needs at least one, except a `.github` repo |

- A key that isn't in this table fails the plan, and so does a folder for an owner the stack doesn't manage. Terraform would otherwise drop an unknown key without a word.
- No security setting is a key. The repo module turns every one in the table below on for every repo GitHub allows it on. Changing that means changing `terraform/modules/repo/`.
- Labels aren't managed: `create-issue` makes them as it needs them.
- Each owner has its own `github` and `restapi` provider and module block, because a token reaches one owner only. The workflow mints one token per owner from `zimmertr-yggdrasil-bot` and passes them as the sensitive map `github_tokens` (#8 step 6.5).

### What Terraform manages

Each setting `initialize-project` gives a new repo (its `repo.md` and `security.md`), and the resource that holds it. The pins are `integrations/github` 6.13.0 and `Mastercard/restapi` 3.0.0. "Tested" means #3 applied it with the App's token and a second plan found nothing to change ([DATA.md](DATA.md#github)). Record: [0024](architectural-decision-records/0024-terraform-providers-and-new-repos.md)

| Setting | Resource and attributes | Tested |
|---|---|---|
| A new repo, except a `.github` repo | `github_repository` with a `template` block naming `zimmertr/yggdrasil-repo-template`, which holds the PR Title and Lint callers, `.github/renovate.json` and a README that `/initialize-project` replaces | yes |
| Squash merge only, titled by the PR (repo.md 9) | `github_repository`: `allow_squash_merge`, `allow_merge_commit`, `allow_rebase_merge`, `squash_merge_commit_title = "PR_TITLE"`, `squash_merge_commit_message = "PR_BODY"` | yes |
| Auto-merge, branch deletion, update branch, no wiki (repo.md 10) | `github_repository`: `allow_auto_merge`, `delete_branch_on_merge`, `allow_update_branch`, `has_wiki`, `has_projects` | yes |
| A PR for every change, 0 approvals, stale reviews dismissed, conversations resolved, required checks, no force-push or deletion (security.md 1 to 4) | `github_repository_ruleset` on `~DEFAULT_BRANCH`: `pull_request` (`required_approving_review_count = 0`, `dismiss_stale_reviews_on_push`, `required_review_thread_resolution`, `allowed_merge_methods = ["squash"]`), `required_status_checks` (`required_check` with `context` and `integration_id`, `strict_required_status_checks_policy = false`), `deletion`, `non_fast_forward`. No bypass actors, so admins are held too | yes |
| No Copilot review (security.md 5) | No `copilot_code_review` rule | n/a |
| Dependabot alerts and security updates (security.md 6) | `github_repository_vulnerability_alerts`, `github_repository_dependabot_security_updates` | yes |
| Dependency updates and their auto-merge (security.md 7 to 9) | `.github/renovate.json`, which the template seeds and which extends the shared preset (0056). TJ's Renovate installation covers every repo of the account | n/a |
| CodeQL default setup (security.md 13) | `restapi_object`: `PATCH /repos/{owner}/{repo}/code-scanning/default-setup` | yes |
| Secret scanning and push protection (security.md 14) | `github_repository`: `security_and_analysis` | yes |
| Immutable releases (security.md 18) | `restapi_object`: `PUT /repos/{owner}/{repo}/immutable-releases` | yes |
| Immutable image tags (security.md 18) | None: GHCR has none, so deploys pin the digest instead (record 0052) | n/a |
| Secrets (security.md 19 and 20) | `github_actions_secret`, `github_dependabot_secret`. A value set this way is stored in state, so #12 decides which, if any, Terraform holds | no |
| Private vulnerability reporting (security.md 21) | `restapi_object`: `PUT /repos/{owner}/{repo}/private-vulnerability-reporting` | yes |
| Every action pinned to a full SHA | `github_actions_repository_permissions`: `sha_pinning_required` | yes |
| The shared issue templates, `SECURITY.md` and `CONTRIBUTING.md`, and a README, in each owner's `.github` repo only | `github_repository_file`, one per file in `community-health-files/`, committed to the default branch by the bot | yes, 2026-11-07 |

A repo named `.github` differs in three ways, with no key in its file (record 0046): its default-branch ruleset lets the bot (App ID 5636772) bypass it, so the bot can commit the shared files, while everyone else still needs a PR; it requires no checks, since it has no CI; and it gets no CodeQL, since it holds no code.

The three `restapi_object` rows fill gaps in `integrations/github`, and each one counts toward the 500-resource budget ([DATA.md](DATA.md#hcp-terraform)). Each sets `ignore_server_additions = true`.
