# Spec 2: remove duplication

## Context

The repo has a workflow per distro and per app, eight near-identical Dockerfiles and three identical openSUSE files. Supporting a distro means editing several places, and they have already drifted apart. This PR gives each fact one home.

**Not in scope:** replacing Make, or changing the helper scripts, the nodenv, pyenv, gh and ghq installers (PR 3), or the git settings (PR 4).

## 1. One CI workflow, no Docker images

Add `.github/workflows/ci.yml`, run on pull requests, pushes to `main`, and weekly to catch breakage in rolling distros.

| Job | Runs on | Steps |
|---|---|---|
| `lint` | Ubuntu runner | `shellcheck` on all shell scripts, `bats tests/` |
| `linux` | Matrix of stock images: `debian:13`, `ubuntu:24.04`, `ubuntu:26.04`, `ubuntu:rolling`, `ubuntu:devel`, `fedora:46`, `opensuse/tumbleweed`, `opensuse/leap` | bootstrap, second `make shell`, then `make app-nodenv app-pyenv`, reload `.bashrc` and run both `test-app-*` targets |
| `macos` | macOS runner | Same as `linux` |
| `freebsd` | FreeBSD VM action, as today | bootstrap, `gmake server` |

- Bootstrap runs with `BOOTSTRAP_DIR` set to the checkout, so CI tests the pushed code.
- openSUSE images need `tar`, `gzip` and `git` installed before the checkout step.
- Linux jobs set `DEBIAN_FRONTEND=noninteractive` and `LC_ALL=C.UTF-8`, replacing the Dockerfiles' locale setup.
- The app steps keep today's coverage until PR 3 replaces them with mise. Nothing is cached and pyenv compiles Python, so allow about 30 minutes per job.
- `gh` and `ghq` get no CI until PR 3. Today their workflows run only when `gh.mk` or `ghq.mk` changes, and PR 3 deletes both files.
- One failing distro doesn't cancel the others, and `ubuntu:devel` may fail without failing the run.

**Delete:**
- `docker/`
- all `base-*.yml`, `common-docker.yml`, all `apps-*.yml` (14 files) and `common-app*.yml` (4 files), `shell-tests.yml`, `github-super-linter.yml` and `.github/workflows/old/`
- the Ubuntu 24.04 Renovate rule from PR 1

Only `ci.yml` and `release-please.yml` remain.

**Trade-offs:** each run installs packages from scratch, so Linux jobs get slower. Super-linter also checked YAML and Markdown, and that goes away.

## 2. Distro files

- `opensuse-leap.mk` and `opensuse-slowroll.mk` become `include make/distro/opensuse-tumbleweed.mk`, as `raspbian.mk` already does for Debian. The files stay, because the `Makefile` picks them by the `ID` in `/etc/os-release`. Only their duplicated content goes.
- Distro and OS package lists drop `fish` and `tmux`, which the `Makefile` already adds everywhere.
- Packages that `bootstrap.sh` also installs (`curl`, `git`, `bash`, `unzip`, `tar`, `sudo`) stay in every list that has them today, even where the `Makefile` adds them too.

## 3. README

- One CI badge instead of the status tables.
- List only targets that exist: `install`, `shell`, `desktop`, `server`, `app-nodenv`, `app-pyenv`, `app-gh`, `app-ghq`, `gh-login`, `test-shell`.
- Supported versions match the CI matrix. The README says Fedora 43-44 today, while CI uses 46.

## Open question

Does anything outside this repo use the `ghcr.io/agl4/init/*` images? If so, keep `docker/` and its build workflow, and PR 3 must drop `make pyenv-deps` and `make nodenv-deps` from the Dockerfiles. Published images stay in the registry until you delete them.

## Verification

1. CI passes on every matrix entry, and a deliberately broken Makefile fails it.
2. `shellcheck` passes. It wasn't available during the review, so expect some fixes in this PR.
3. For each distro, `make -n install` shows the same packages before and after. Only duplicates disappear.
