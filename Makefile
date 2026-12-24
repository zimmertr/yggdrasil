# Every check CI runs, runnable the same way here. Each target runs in a
# container from compose.yml; nothing installs on the workstation
# (docs/DEVELOPMENT.md, decision record 0018).

# -T: no pseudo-terminal, so output redirected to a file carries no terminal
# control characters.
RUN := docker compose run --rm -T

# CI passes --format=github, so findings show as annotations on the PR.
ZIZMOR_ARGS ?=

.PHONY: check actionlint zizmor semgrep shellcheck ansible-lint bats terraform fmt validate test tflint trivy docs links em-dash

# Everything the PR checks run.
check: actionlint zizmor semgrep shellcheck ansible-lint bats docs terraform

# The actionlint job, over every workflow. The image bundles shellcheck, so
# run: blocks are checked too.
actionlint:
	$(RUN) actionlint -color

# The zizmor job: GitHub Actions security, over workflows, actions and
# dependabot.yml. The pedantic persona also fails a hash pin without its
# version comment, and any ${{ }} inside run:. Decision record 0019.
zizmor:
	$(RUN) zizmor --persona=pedantic $(ZIZMOR_ARGS) .

# The semgrep job: a Dockerfile FROM with a tag carries a digest too. Decision
# record 0037.
semgrep:
	$(RUN) semgrep semgrep scan --metrics=off --disable-version-check --error --config r/dockerfile.audit.dockerfile-source-not-pinned.dockerfile-source-not-pinned .

# The shellcheck job: every script file, found by compose.yml's shellcheck
# service. actionlint covers the run: blocks.
shellcheck:
	$(RUN) shellcheck

# The ansible-lint job. This repo has no Ansible, so it passes with nothing
# linted.
ansible-lint:
	$(RUN) ansible-lint

# The tests of scripts/ and actions/ (decision record 0067).
bats:
	$(RUN) bats tests/bats

# The terraform module's five jobs, run on this repo's Terraform. Decision
# record 0042.
terraform: fmt validate test tflint trivy

# The same list checks.yml passes the module as `directories`.
TF_DIRS := terraform/github terraform/cloudflare terraform/modules/repo terraform/modules/org

fmt:
	$(RUN) terraform fmt -recursive -check -diff

# init and each check share one container, where compose.yml keeps
# Terraform's working files.
validate test:
	@set -e; for dir in $(TF_DIRS); do \
		echo "terraform $@ $$dir"; \
		$(RUN) --entrypoint sh terraform -c 'terraform -chdir="$$1" init -backend=false -input=false > /dev/null && terraform -chdir="$$1" $@' sh "$$dir"; \
	done

# tflint's bundled recommended rules, as the module runs it.
tflint:
	$(RUN) tflint --recursive --format=compact

# defaults/trivy.yaml, as the module runs it.
trivy:
	@set -e; for dir in $(TF_DIRS); do \
		echo "trivy config $$dir"; \
		$(RUN) trivy config --quiet --misconfig-scanners=terraform --exit-code=1 --config=defaults/trivy.yaml "$$dir"; \
	done

# The lint module's docs job.
docs: links em-dash

# README.md is named as well as globbed: a glob that matches nothing passes
# with nothing checked, but a named file that's missing fails.
DOCS_NAMED := README.md

# Every relative link in the docs, and the heading it points at. Offline:
# web links are not checked here.
links:
	$(RUN) lychee --offline --include-fragments --no-progress $(DOCS_NAMED) './**/*.md'

# No em dash in any doc (decision record 0017). The pattern is the character's
# UTF-8 bytes, so this file holds no em dash itself. Only grep's "no match"
# (exit 1) passes: a match (0) or a grep error (2) fails, so a broken grep
# can't pass silently.
em-dash:
	$(RUN) shell sh -c 'grep -rn --include="*.md" --exclude-dir=.git --exclude-dir=node_modules "$$(printf "\342\200\224")" .; test $$? -eq 1'
