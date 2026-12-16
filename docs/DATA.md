# Upstream providers

Each service yggdrasil talks to: what it uses there, where that provider's limits and terms are, and every quirk found, dated. This page links to each provider's own limits instead of copying the numbers, because the providers change them. Every link was checked on 2026-11-05.

## GitHub

Uses: Actions (the modules and yggdrasil's own CI), the REST and GraphQL APIs (through Terraform's `integrations/github` provider and `gh`), GitHub Apps, and Dependabot.

- Limits: [REST API rate limits](https://docs.github.com/en/rest/using-the-rest-api/rate-limits-for-the-rest-api), [GitHub App rate limits](https://docs.github.com/en/apps/creating-github-apps/registering-a-github-app/rate-limits-for-github-apps), [Actions limits](https://docs.github.com/en/actions/reference/limits).
- Terms: [GitHub Terms of Service](https://docs.github.com/en/site-policy/github-terms/github-terms-of-service).
- Provider: [`integrations/github`](https://registry.terraform.io/providers/integrations/github/latest/docs).

Quirks:

- 2026-11-05: Dependabot's metadata reads a calendar-versioned package's year change as a major. tzdata 2025.2 to 2026.6 came through as `version-update:semver-major` (zimmertr/hevy-trainer-sync#36), so it waits for TJ even under patch-and-minor auto-merge.
- 2026-11-05: a caller can pass only stored secrets to a reusable workflow, never a token it minted in an earlier job. A caller job also can't set `environment:`, so a module that needs an environment takes its name as an input.
- 2026-07-30 ([changelog](https://github.blog/changelog/2026-07-30-reference-same-repository-actions-with-self-repository-syntax/)): `uses: $/path` is the repo's own action or reusable workflow at the running commit, with no checkout, on runner 2.336.0 or newer. zizmor 1.32.0 asks for it in place of `./`. It covers `uses:` only, so a module still checks itself out to read a file such as `defaults/GitVersion.yml` (0022). actionlint 1.7.12 rejects it and doesn't know `job.workflow_repository` or `job.workflow_sha`; `.github/actionlint.yaml` ignores those three messages.
- 2026-11-21 ([workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax)): in a reusable workflow, `$/` resolves to the workflow's own repo, not its caller's: "`$/` always resolves against the repository of the file it appears in, not the repository that called it." So a module calls yggdrasil's `actions/` as `uses: $/actions/<name>`, with no checkout, and #145's release dry run and `PR Title` ran them from this repo. actionlint 1.7.12 rejects it in a step too, and `.github/actionlint.yaml` ignores that message.
- 2026-11-21, GitHub's ubuntu-24.04 image readme: GitHub CLI 2.104.0, Docker-Buildx 0.39.0, yq 4.54.3 and Helm 3.22.1 come installed. Helm 3 is behind the version `actions/setup-helm` pins, so it downloads its own.
- 2026-11-21: zizmor 1.32.0 flags a write to `$GITHUB_PATH` in a composite action (`github-env`, high). `actions/setup-helm` installs into `/usr/local/bin` instead, which is already on the runner's `PATH`.
- 2026-11-05: a PR's merge commit carries GitHub's "Merge ... into ..." message, so GitVersion run on it can't see the PR title. The release module's dry run builds the squash commit the merge will make instead, and on #28 gave v0.2.0 for a `feat` that followed #25's `feat(defaults)` with no tag yet: GitVersion counted past the `v0.1.0` seed.

Found in #3 with two throwaway repos, a module and a caller pinning it by SHA with `sha_pinning_required` on. The repos are deleted when #3 closes, so the evidence is quoted here rather than linked.

- 2026-11-05: inside a module's job, `job.workflow_repository`, `job.workflow_sha` and `job.workflow_ref` name the module's own repo and the commit the caller pinned. The `github.workflow_*` contexts name the caller's workflow instead. The OIDC token's `job_workflow_sha` claim matches `job.workflow_sha`, but needs `id-token: write`. A checkout of `job.workflow_repository` at `job.workflow_sha` loaded the module's files, and its composite action ran from that checkout. Record: [0022](architectural-decision-records/0022-modules-load-their-own-files-from-the-job-context.md)
- 2026-11-05: a module's check is named `<caller job name> / <module job name>`, for example `Plain / Probe`.
- 2026-11-05: a module job with `environment: ${{ inputs.environment }}` runs with no environment when the input is empty, and an empty `environment` claim in its OIDC token.
- 2026-11-05: with `secrets: inherit`, a module gets the caller's repo secrets, plus its environment secrets in a job that sets the environment. In a run Dependabot starts, it gets only the Dependabot secrets. Repo and environment secrets arrive empty, even in the job that sets the environment.
- 2026-11-05: a `concurrency` group in the caller, with none in the module, cancels the caller's earlier run when a second starts.
- 2026-11-05: Dependabot's `github-actions` ecosystem reads a SHA-pinned module call with its `# vX.Y.Z` comment, and rewrites both. Its dependency name is the workflow path, `<owner>/<repo>/.github/workflows/<file>.yml`, so an `ignore` rule that names only the repo matches nothing. `dependabot/fetch-metadata` reported `version-update:semver-minor` for 0.1.0 to 0.2.0 and `version-update:semver-patch` for 0.2.0 to 0.2.1.
- 2026-11-05: with no `cooldown` set, Dependabot still held a two-minute-old release back: "Days since release : 1 (cooldown days 3)". With `cooldown: default-days: 0`, the next run opened the PR at once. So a consumer without its own `cooldown` gets a yggdrasil release three days after it ships, which is what TJ chose: each consumer sets those three days explicitly (0023). yggdrasil's own updates wait seven (0021).
- 2026-11-05: Renovate 44.221.0 with `config:recommended` reads the same pin and comment. It names the dependency by repo, `<owner>/<repo>`, and called v0.2.0 to v0.2.1 `patch` and v0.2.1 to v0.3.0 `minor`, not breaking, so Kubernetes-Manifests' patch-and-minor auto-merge would take a 0.x minor. It was a dry run in a container; the probe never had the Renovate app.
- 2026-11-11: Renovate ages a Docker image only from Docker Hub's push date. GHCR, Quay and ECR give no date, and since Renovate 42 `minimumReleaseAgeBehaviour` defaults to `timestamp-required`, which holds such an update forever once `minimumReleaseAge` is set. Security updates skip `minimumReleaseAge`. This is from Renovate's docs ([minimum release age](https://docs.renovatebot.com/key-concepts/minimum-release-age/)), not from a test.
- 2026-11-16: Renovate 44.244.0 merges a PR itself only when every check run on its head commit is `success`, `skipped` or `neutral`. It reads a `cancelled` run as pending, and waits for it forever (`getBranchStatus` in `lib/modules/platform/github/index.ts`). When Renovate rebases a PR, it pushes and edits the body at once, so `pr-title.yml` started twice on the same commit, and its `cancel-in-progress` group cancelled the first run. GitHub reads only the latest run of each check, so the PRs showed clean, with auto-merge enabled, and six yggdrasil patch bumps sat open for two days (zimmertr/Ender-6-Klipper-Guide#14 among them). The module has no group since v2.0.4.
- 2026-11-16, Bluebird release run 43914664500 and Kubernetes-Manifests PRs #2213 and #2218: `peter-evans/create-pull-request` v8.1.2 runs `git reset --hard origin/main` on the fetch `actions/checkout` made, and never fetches the base again. A bump that fetched main within a second of the previous bump's merge opened #2218 on the stale commit, conflicting from the start. GitHub runs no `pull_request` workflow for a PR that conflicts with its base, so its required checks never appeared, and armed auto-merge never fired. It sat six and a half hours until a hand rebase (#123).
- 2026-11-21: Renovate ages a Terraform provider. It opened https://github.com/zimmertr/yggdrasil/pull/131 for cloudflare 5.29.0 on 2026-11-19 at 04:52 UTC, seven days and five hours after the provider's GitHub release, so a provider's `minimumReleaseAge` holds. Record: [0062](architectural-decision-records/0062-riskiest-upstreams-wait-30-days.md)
- 2026-11-21, Mend's job log for zimmertr/Dotfiles: Mend ran Renovate there once, on 2026-11-12, ten minutes before the repo gained `.github/renovate.json`. It found no config and nothing to update ("Repository has no package files - skipping"), marked the repo `status: disabled`, and no job ran there again for nine days, through later pushes, though the Renovate App covered every repo. A job TJ started by hand from the repo's page on developer.mend.io opened the Dependency Dashboard and the first bump at once (zimmertr/Dotfiles#12 and #13).
- 2026-11-21: Renovate opens a fix for a Dependabot alert within about a minute of Dependabot's own PR (zimmertr/bluebird#940 beside #939, zimmertr/trailhead#44 beside #43), with no wait: its source forces each alert's rule after every configured rule, with `minimumReleaseAge: null` (`lib/workers/repository/init/vulnerability.ts`). That rule matches by package name, so it fixes only a dependency Renovate extracts from a manifest, never one that only a lock file names, and `transitiveRemediation` is gone from its options. Dependabot does fix those, and closes its own PR once Renovate's merges the same fix (zimmertr/bluebird#939). Record: [0063](architectural-decision-records/0063-dependabot-security-updates-stay-on.md)
- 2026-11-21, from GitHub's docs and each action's README: on GitHub Free, three features work only on a public repo. Dependency review needs GitHub Code Security or Advanced Security on a private repo ([About dependency review](https://docs.github.com/en/code-security/supply-chain-security/understanding-your-software-supply-chain/about-dependency-review)). The Scorecard action needs Advanced Security on a private repo, and so does the code scanning upload its results go to (`ossf/scorecard-action`'s README). Artifact attestations in a private repo need GitHub Enterprise Cloud (`actions/attest`'s README). So Resume, homelab-ipam and hevy-app-audit call neither the dependency-review nor the scorecard module, and attest nothing (#133).
- 2026-11-05: `GITHUB_TOKEN`, which never holds the Workflows permission, merged a Dependabot PR that edits `.github/workflows` (`gh pr merge --squash`, merged by `app/github-actions`). That merge started no `on: push` workflow, so a consumer merged that way never releases. The App token is still needed, to start the consumer's push workflows, not for the Workflows permission. Arming auto-merge with `--auto` was not tested.
- 2026-12-07: `gh release create --target <commit>` with the job's `GITHUB_TOKEN` and `contents: write` answered `HTTP 403: Resource not accessible by integration` three times in hevy-garmin-sync's releases (2026-11-10, 2026-11-14 and 2026-12-08 UTC). Each time main had moved past the commit, and the merge that moved it changed a file under `.github/workflows`. A release made on 2026-11-25, about a minute after a merge that changed no workflow file, went through. GitHub documents no such rule, so it is read from those four runs. Record: [0069](architectural-decision-records/0069-release-reads-mains-head-again-before-the-tag.md)

Terraform, run in a workflow with an installation token for `zimmertr`, with `integrations/github` 6.13.0, `Mastercard/restapi` 3.0.0 and Terraform 1.16.7:

- 2026-11-05: an installation token can't create a repo under `zimmertr` with `POST /user/repos`. GitHub answered 403 "Rate Limit Exceeded" on the job's first call, twice, on two runs. A plain `github_repository` create calls that endpoint under a personal account. Generating from a template (`POST /repos/{owner}/{template}/generate`) worked with the same token, and so did a `github_repository` with a `template` block, which calls it. Record: [0024](architectural-decision-records/0024-terraform-providers-and-new-repos.md)
- 2026-11-05: every setting in `initialize-project`'s `repo.md` and `security.md` applied to an imported repo, and a second plan found nothing to change. Read back afterwards: squash only with `PR_TITLE` and `PR_BODY`, auto-merge, branch deletion, update branch, wiki and projects off, secret scanning and push protection, Dependabot alerts and security updates, `sha_pinning_required`, private vulnerability reporting, immutable releases, CodeQL default setup for `actions`, and an active ruleset on the default branch. [CONFIGURATION.md](CONFIGURATION.md#what-terraform-manages) maps each setting to its resource.
- 2026-11-05: `integrations/github` 6.13.0 has no resource for private vulnerability reporting (integrations/terraform-provider-github#2399), immutable releases (#2746) or CodeQL default setup (#1648, closed as stale). `restapi_object` manages each one. It needs `ignore_server_additions = true`, or every field GitHub returns lands in `data` and every plan shows a change. `PUT .../immutable-releases` refuses a body ("enabled" is not a permitted key), so its `data` is `{}`, and Terraform won't notice if someone turns it off by hand.
- 2026-11-05: CodeQL's default setup reports `languages: []` until its first analysis finishes, about a minute after it is configured, so a plan inside that minute shows one change.
- 2026-11-05: `github_branch_protection` names required checks by name only. `github_repository_ruleset`'s `required_check` also takes the `integration_id` of the app that must report it (15368 for GitHub Actions), which yggdrasil's own protection pins today.
- 2026-11-05: once a ruleset requires PRs on main, the App can't commit to main either: `github_repository_file` failed with "409 Repository rule violations found" until the file was created before the ruleset. The App isn't a bypass actor.
- 2026-11-05: the App's current permissions covered every call above. Org-level settings were not exercised.
- integrations/terraform-provider-github#3223, open: `sha_pinning_required = false` is silently ignored. yggdrasil only sets it to `true`.
- 2026-11-05: a fine-grained PAT binds to one owner, and the Bluebird-Forecast org caps its lifetime at 366 days (zimmertr/bluebird#311).
- GitHub has no API to create an org. TJ creates each one in the UI, and Terraform takes over from its import.
- 2026-11-25: GitHub has no API that uploads a repo's social preview, and `integrations/github` 6.13.0 has no setting for one, so TJ uploads each under the repo's Settings, Social preview. GraphQL only reads it back: `gh api graphql -f query='{repository(owner:"O",name:"R"){usesCustomOpenGraphImage openGraphImageUrl}}'` returns `usesCustomOpenGraphImage: true` once one is set.
- 2026-11-07: GitHub returns a repo's merge settings (`allow_merge_commit`, `allow_rebase_merge`, `squash_merge_commit_title` and the rest) only to a token that can change the repo. A plan with Administration read saw them as `false` or unset (record 0047).
- 2026-11-07: an imported `github_repository` prints every attribute in the plan, `etag` included, and `etag` differs for every token, so an import's PR plan never matches the apply's (record 0048). Once a repo is in state, the plan hides it.
- 2026-11-07: `github_repository_file` with `branch` set checks that the branch exists first, and an empty repo has no branch until its first commit, so all 24 file writes into the new `.github` repos failed with `404 Not Found`. Without `branch`, the provider writes to the default branch (`integrations/github` 6.13.0, `resource_github_repository_file.go`).
- 2026-11-10: `dflook/terraform-plan` cuts a plan too big for a PR comment off with "Plan is too large to fit in a PR comment. See the full plan in the workflow log", and `dflook/terraform-apply` then compares main's plan against the cut-off copy and refuses. #57's comment was cut at 1,140 lines.
- 2026-11-10: with merge commits off, GitHub accepts but doesn't save a change to `merge_commit_title` or `merge_commit_message`. Bootstrap-Proxmox, imported with `PR_TITLE` and `BLANK`, kept them through #60's apply, and #61's plan showed the same change again. The repo module ignores both.
- 2026-11-10: on GitHub Free, a private repo accepts but doesn't save `allow_auto_merge = true`. Resume still read `false` after #61's apply. The repo module turns auto-merge on for public repos only.
- 2026-11-21: on a GitHub-hosted runner, `docker run -p` publishes the port at once, and Docker's proxy accepts a connection and resets it until the app inside listens. curl's `--retry-connrefused` doesn't retry that (exit 56, "Connection reset by peer"), so the lighthouse module's health wait failed on trailhead's web image (zimmertr/trailhead#58, twice) and on Bluebird's (zimmertr/bluebird#988). `--retry-all-errors` retries it.
- 2026-11-21: `actions/attest` 4.2.2 with `push-to-registry` reads only Docker's credentials, so after a chart pushed through `helm registry login` it failed with "No credentials found for registry ghcr.io", in the first chart releases of zimmertr/bluebird-helm and zimmertr/trailhead-helm. The chart and the tag were already out. The release module logs Docker in too.

## GHCR

Uses: the images the release module pushes, at `ghcr.io/<owner>/<name>` (#9). Record: [0052](architectural-decision-records/0052-images-go-to-ghcr-pinned-by-digest.md)

- Limits and terms: [Working with the Container registry](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry).
- 2026-11-10, a probe workflow in https://github.com/zimmertr/yggdrasil/pull/73, with only the job's `GITHUB_TOKEN` and `packages: write`: an image tag pushed twice took the second push (the digest changed), and so did a Helm chart version pushed twice with `helm push` to `oci://ghcr.io/zimmertr`. Both new packages started public and linked to `zimmertr/yggdrasil`, the chart with no source label. A private repo and an org weren't tried.
- 2025-10-13, on GitHub's Immutable Releases discussion (community discussion 171210): immutable tags are "not yet available in GHCR". The feature request (discussion 181783) was still open on 2026-09-04.

## Docker Hub

Uses: none directly. Its images are pulled through `mirror.gcr.io`, and Renovate reads their tags and publish dates from it. Nothing has been pushed since 2026-11-11, when Bluebird's images and chart moved to GHCR, the last after #9. The tags pushed before then stay, because older chart versions name them. Record: [0070](architectural-decision-records/0070-docker-hub-images-come-through-mirror-gcr-io.md)

- Limits: [Docker Hub usage and limits](https://docs.docker.com/docker-hub/usage/).
- Terms: [Docker Terms of Service](https://www.docker.com/legal/docker-terms-service/).
- Provider: [`docker/docker`](https://registry.terraform.io/providers/docker/docker/latest/docs).
- 2026-12-16, from about 20:26 UTC: every zimmertr/bluebird job that pulled from Docker Hub on GitHub's runners failed within seconds, first with "authentication required - incorrect username or password", then with "429 Too Many Requests" from `https://auth.docker.io/token`. Re-runs ten and fifteen minutes later failed the same way. GitHub's status page showed nothing wrong.

## mirror.gcr.io

Uses: every Docker Hub image a repo pins, the tool images in `compose.yml` and BuildKit among them. Record: [0070](architectural-decision-records/0070-docker-hub-images-come-through-mirror-gcr-io.md)

- Terms: [Pull cached Docker Hub images](https://cloud.google.com/artifact-registry/docs/pull-cached-dockerhub-images).
- 2026-12-16, anonymous manifest requests: it served every digest the repos pinned from Docker Hub, official images and user repos alike, with no login. Its `python:3.15-slim`, `python:3.15-alpine` and `postgres:19-alpine` tags had Docker Hub's digests.

Quirks, found in #3 with the throwaway repo `zimmertr/yggdrasil-probe`:

- 2026-11-05: `docker/docker` 0.7.0's `docker_hub_repository` created a public repo with `immutable_tags_settings = { enabled = true, rules = [".*"] }`, and a second plan found nothing to change. Pushing `v1` again with different content was refused: "tag v1 is already assigned to an image in this repository and cannot be updated due to immutability settings".
- 2026-11-05: the provider logs in with a username and a personal access token. An older token that could log in, but whose scope was never recorded, failed with "access denied: insufficient scope". The run passed with a token TJ made for it, asked for with the Read, Write, Delete scope.

## Cloudflare

Uses: `terraform/cloudflare`, moved from Kubernetes-Manifests (#10).

- Limits: [Cloudflare API rate limits](https://developers.cloudflare.com/fundamentals/api/reference/limits/).
- Terms: [Cloudflare Website and Online Services Terms](https://www.cloudflare.com/website-terms/).
- Provider: [`cloudflare/cloudflare`](https://registry.terraform.io/providers/cloudflare/cloudflare/latest/docs).

## HCP Terraform

Uses: state and locks for every stack, in org `Yggdrasil-Org`, in local execution mode.

- Docs: [HCP Terraform](https://developer.hashicorp.com/terraform/cloud-docs) and [workspace settings](https://developer.hashicorp.com/terraform/cloud-docs/workspaces/settings).
- Pricing: [HashiCorp pricing](https://www.hashicorp.com/en/pricing).
- Terms: [HashiCorp Website Terms of Service](https://www.hashicorp.com/en/terms-of-service). It covers hashicorp.com itself (last updated March 2018), not the use of HCP Terraform, and the service agreement is not linked here yet.

Both HashiCorp pages answer scripted requests with HTTP 429, so TJ checked them in a browser on 2026-11-05.

Quirks:

- 2026-11-05: `Yggdrasil-Org` is on the Free plan, with a 500 managed-resource limit and no charge (its **Plan & billing** page, read by TJ). The limit covers the whole org, every stack together. HashiCorp's [plans overview](https://developer.hashicorp.com/terraform/cloud-docs/overview): "Free organizations are limited to 500 managed resources."
- 2026-11-05: a managed resource is a `mode = "managed"` resource in a state file HCP Terraform holds, counted from its first plan or apply. Data sources and null resources don't count. Local execution mode still counts, because the state still lives in HCP. HashiCorp's blog post "Continuing HCP Terraform's enhanced free tier experience" defines it, and [Estimate HCP Terraform cost](https://developer.hashicorp.com/terraform/cloud-docs/overview/estimate-cost) shows where to see the org's count. The legacy user-based Free plan ended on 2026-03-31.
- 2026-11-05: the pricing page lists only the paid plans (Essentials, Standard, Premium, each priced per managed resource per month), so it doesn't show the Free plan at all.
- 2026-11-21, the [plans overview](https://developer.hashicorp.com/terraform/cloud-docs/overview#technical-limits)'s technical limits: the Free plan allows 500 managed resources, unlimited workspaces, one concurrent remote run and one concurrent agent run, and can't buy more concurrency. "Free plan: No charge for up to 500 managed resources." The run limits don't reach yggdrasil today, because its plans and applies run in Actions in local execution mode.

- 2026-11-05: the org name `yggdrasil` was already taken. TJ renamed the existing `Kubernetes-Manifests` org to `Yggdrasil-Org` instead, which kept the Cloudflare workspace and its state in place (Kubernetes-Manifests#1888).
