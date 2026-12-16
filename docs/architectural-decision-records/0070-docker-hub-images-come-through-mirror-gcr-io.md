# 0070. Every repo pulls its Docker Hub images through mirror.gcr.io, and no CI job logs in to Docker Hub

- Status: Accepted. Supersedes 0062 in part (Trivy is pinned from Docker Hub, and mikefarah/yq waits 30 days) and 0067 in part (the runner tools are git, gh, docker and curl)
- Date: 2026-12-16
- Decider: TJ, 2026-12-16, after Bluebird's CI failed on Docker Hub pulls: "DockerHub rate limiting is a fundamental issue that effects everything. So if we can find viable stbale and constantly updated alternatives on ghcr or whatever we should move everything to those." Asked where from, "mirror.gcr.io for all"; asked whether CI should also log in to Docker Hub, "No, not after the move". On the two actions that pin a Docker Hub image inside them, "Runner's own yq" for mikefarah/yq, and "Leave them" for dflook's Terraform actions.
- Issues and PRs: none
- Cited in code as: record 0070, in `defaults/renovate.json`, `compose.yml` and the docker-build, pr-preview and release modules, and in Kubernetes-Manifests' `pr.yml`
- Guide: [`CLAUDE.md`](../../CLAUDE.md), Rules, "Docker Hub images come through mirror.gcr.io"

## Context

On 2026-12-16 from about 20:26 UTC, every Bluebird job that pulled from Docker Hub failed within seconds, first with "authentication required - incorrect username or password" and then with a 429 from `auth.docker.io/token`. Re-runs failed the same way. The pulls included the BuildKit image `docker buildx create` fetches, so the docker-build and pr-preview modules failed too, and the lint module's `compose.yml` pins most of its tools from Docker Hub. Every repo of TJ's pinned at least one Docker Hub image.

## Decision

- Every image a repo pins from Docker Hub is named `mirror.gcr.io/<name>`, and an official image `mirror.gcr.io/library/<name>`, with the same tag and digest as before. That holds for Dockerfiles, compose files, Makefiles, scripts and workflows, local-only tools included.
- The docker-build, pr-preview and release modules start BuildKit as `mirror.gcr.io/moby/buildkit:buildx-stable-1`, the tag buildx pulls from Docker Hub by default, and the release module's SBOM runs `mirror.gcr.io/docker/buildkit-syft-scanner:stable-1`, the scanner `sbom: true` pulls from Docker Hub.
- `defaults/renovate.json` holds `registryAliases: {"mirror.gcr.io": "docker.io"}`. Renovate looks a mirrored image up as `docker.io/<name>`, so it reads Docker Hub's tags and publish dates and every wait still holds. A rule that names a mirrored image matches that `docker.io/` name, or the `mirror.gcr.io/` name with `matchDepNames`.
- The release module runs the runner's own `yq` in place of `mikefarah/yq`'s action, whose image comes from Docker Hub.
- No CI job logs in to Docker Hub.
- An image whose publisher ships it only outside Docker Hub (GHCR, Quay, MCR) stays where it is.
- dflook's `terraform-plan` and `terraform-apply` stay as they are, though their image comes from Docker Hub: only yggdrasil's own Terraform runs them.

## Evidence

- 2026-12-16, anonymous manifest requests: `mirror.gcr.io` served every digest TJ's repos pinned from Docker Hub, from official images and user repos alike (`moby/buildkit`, `tonistiigi/binfmt`, `rhysd/actionlint`, `semgrep/semgrep`, `koalaman/shellcheck-alpine`, `bats/bats`, `helmunittest/helm-unittest`, `zenika/alpine-chrome`, `dagandersen/argocd-diff-preview` and `kindest/node` among them). Its `python:3.15-slim`, `python:3.15-alpine` and `postgres:19-alpine` tags had the same digests as Docker Hub's. GHCR served only Trivy, hadolint and nginx-unprivileged, and ECR Public only the official images, Terraform, Trivy and nginx-unprivileged. One ECR Public request answered 429.
- 2026-12-16: astral-sh/uv-dev#3469 reported `auth.docker.io` answering a login with a Cloudflare challenge page the same day. A login goes through `auth.docker.io` too, so a token would not have carried the jobs through.
- 2026-11-21, GitHub's ubuntu-24.04 image readme: yq 4.54.3 comes installed, the version `mikefarah/yq`'s action pinned ([`docs/DATA.md`](../DATA.md#github)).
- 2026-12-16, on https://github.com/zimmertr/yggdrasil/pull/174: with the images above on the mirror, the release test built and pushed through the mirror's BuildKit, binfmt and SBOM scanner while Docker Hub still refused logins. `Release / Push Chart` failed pulling `mikefarah/yq`'s image, and both Terraform plans failed pulling dflook's.
- 2026-12-16, Renovate's source: the dockerfile, docker-compose and github-actions managers resolve `registryAliases` for an image, and since Renovate 44.231.0 the regex managers do as well (renovatebot/renovate#28699). The image's `packageName` becomes `docker.io/<name>` and its `depName` keeps the mirror's name, which is what an update writes back.

## Alternatives rejected

- Log in to Docker Hub in every job: a token to store and rotate, no help when `auth.docker.io` itself fails, and no secret for a fork's PR or a Dependabot PR without a second copy.
- The publisher's own registry where one exists, the mirror elsewhere: three registries instead of one, and GHCR and ECR give Renovate no publish date, so those images would skip their wait unless the alias covered them too.
- ECR Public for the official images: it doesn't carry most of the tools, and it rate-limited a probe.
- A registry mirror in each runner's daemon: it needs a daemon restart in every job, and BuildKit's own pulls don't read it.
- `mikefarah/yq` and dflook's actions through `uses: docker://` on the mirror: each copies how the action passes its inputs, which a release of the action can change. For dflook it means writing out every input, since an action's defaults don't apply.

## Consequences

- `mirror.gcr.io` is Google's cache of Docker Hub. A tag it hasn't cached is fetched from Docker Hub on first pull, so a brand-new release can still fail while Docker Hub is down. Anything already cached keeps working.
- A new Docker Hub image has to be written with the mirror's name. Nothing refuses a bare one.
- The preset's alias has no effect in a repo whose Renovate runs below 44.231.0 for the regex managers, or in a repo that doesn't extend the preset.
- yggdrasil's Terraform plans and applies still fail while Docker Hub refuses pulls, and pass on a re-run afterwards.
- The release module's `yq` moves with GitHub's runner image, not with a pin.
