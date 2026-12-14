# Spec 3: remove duplication

## Context

After PR 2, the repo still has a workflow per distro, seven near-identical Dockerfiles, three identical openSUSE files and about 45 `git config` commands. Supporting a distro means editing several places, and they have already drifted apart. This PR gives each fact one home.

**Not in scope:** replacing Make, or rewriting the helper scripts.

## 1. One CI workflow, no Docker images

Add `.github/workflows/ci.yml`, run on pull requests, pushes to `main`, and weekly to catch breakage in rolling distros.

| Job | Runs on | Steps |
|---|---|---|
| `lint` | Ubuntu runner | `shellcheck` on all shell scripts, `bats tests/` |
| `linux` | Matrix of stock images: `debian:13`, `ubuntu:24.04`, `ubuntu:26.04`, `ubuntu:rolling`, `ubuntu:devel`, `fedora:46`, `opensuse/tumbleweed`, `opensuse/leap` | bootstrap, second `make shell`, `make app-mise`, `make test-app-mise` |
| `macos` | macOS runner | Same as `linux` |
| `freebsd` | FreeBSD VM action, as today | bootstrap, `gmake server` |

- Bootstrap runs with `BOOTSTRAP_DIR` set to the checkout, so CI tests the pushed code.
- openSUSE images need `tar`, `gzip` and `git` installed before the checkout step.
- Linux jobs set `DEBIAN_FRONTEND=noninteractive` and `LC_ALL=C.UTF-8`, replacing the Dockerfiles' locale setup.
- One failing distro doesn't cancel the others, and `ubuntu:devel` may fail without failing the run.

**Delete:**
- `docker/`
- all `base-*.yml`, `common-docker.yml`, `apps-mise.yml`, `shell-tests.yml`, `github-super-linter.yml` and `.github/workflows/old/`
- the Ubuntu 24.04 Renovate rule from PR 1

Only `ci.yml` and `release-please.yml` remain.

**Trade-offs:** each run installs packages from scratch, so Linux jobs get slower. Super-linter also checked YAML and Markdown, and that goes away.

## 2. Distro files

- `opensuse-leap.mk` and `opensuse-slowroll.mk` become `include make/distro/opensuse-tumbleweed.mk`, as `raspbian.mk` already does for Debian.
- Distro and OS package lists drop `curl fish git tmux bash`, which the `Makefile` already adds everywhere.

## 3. Git settings in a real config file

Replace the `git config` commands in `make/base/git.mk` with `src/git/config`, installed as `~/.config/git/init.config`.

- `~/.config/git/config` loads it through an `[include]` at the **top**, so anything set on the machine itself wins.
- **First run only:** back up `~/.config/git/config`, remove the keys the new file defines, then add the include. Without this, old values would hide later changes from the repo. Other keys and includes stay.
- `ghq.root` stays a `git config` command, because it can hold extra machine-specific paths.

**Watch out:** the first run removes *all* values of those keys, including any extra `credential.helper` you added by hand. They remain in the backup.

## 4. README

- One CI badge instead of the status tables.
- List only targets that exist: `install`, `shell`, `desktop`, `server`, `app-mise`, `gh-login`, `test-shell`.
- Supported versions match the CI matrix. The README says Fedora 43-44 today, while CI uses 46.

## Open question

Does anything outside this repo use the `ghcr.io/agl4/init/*` images? If so, keep `docker/` and its build workflow. Published images stay in the registry until you delete them.

## Verification

1. CI passes on every matrix entry, and a deliberately broken Makefile fails it.
2. `shellcheck` passes. It wasn't available during the review, so expect some fixes in this PR.
3. For each distro, `make -n install` shows the same packages before and after. Only duplicates disappear.
4. `git config --list` gives the same effective settings before and after on a machine with existing config. A second `make git` changes nothing.
5. A setting added by hand to `~/.config/git/config` overrides the repo's value and survives `make git`.
