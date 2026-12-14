# Spec 1: fix the bugs

## Context

The review found bugs that leave machines misconfigured, skip monitoring, or make CI test the wrong code. This PR fixes them without restructuring anything.

**Not in scope:** bugs in files PR 2 deletes (`gh.mk`, `ghq.mk`, missing Slowroll/Raspbian app targets) and README corrections (PR 2 and PR 3).

## Bootstrap and CI

| File | Problem | Fix |
|---|---|---|
| `bootstrap.sh` | Always clones `main`, because it ignores `BOOTSTRAP_BRANCH` | Use `BOOTSTRAP_BRANCH`, then `BRANCH`, then `main`. The Dockerfiles already pass it, so they need no change |
| `bootstrap.sh` | Can't install from an existing checkout | If `BOOTSTRAP_DIR` is set, use it and skip the clone |
| `bootstrap.sh` | `cleanup` is never called | Call it on `EXIT`, but only for a directory the script cloned itself |
| `common-docker.yml` | Trailing space in the branch build argument | Remove it, now that the value is used |
| `base-macos.yml`, `base-freebsd.yml`, `common-app*-macos.yml` | Test `main`, not the checkout | Set `BOOTSTRAP_DIR` to the checkout |
| `docker/ubuntu-24.04/Dockerfile` | Builds from `ubuntu:26.04` | Back to `24.04`, plus a Renovate rule so it isn't bumped again |
| `shell-tests.yml`, `Makefile` | CI runs one of the two test files | Both run `bats tests/` |
| `github-super-linter.yml` | Compares against `master` | `main` |

## Make

| File | Problem | Fix |
|---|---|---|
| `make/base/ssh.mk` | Adds `fish` instead of `ssh`, so the SSH config is never installed | Add `ssh`, and install with a backup (`install -b`) |
| `make/base/scripts.mk`, `kde.mk` | Changed files never reach machines that already have them | Make each installed file depend on its own source file |
| `make/base/bash.mk` | `conf.d` loads in random order | Sort it, and replace the old loader line in existing `.bashrc` files |
| `make/os/Darwin.mk` | `darwin-brew-upgrade` runs `brew update` | Run `brew upgrade` |
| `make/server/ssh-server.mk` | Wrong service name on Fedora and openSUSE | `ssh` on Debian, Ubuntu and Raspbian; `sshd` elsewhere |
| `make/server/ssh-server.mk` | Restarts sshd without checking the config | Run `sshd -t` on the new file first, and stop if it fails |
| `make/server/ssh-server.mk` | CI installs its config under a name sshd never reads | Install it as `/etc/ssh/sshd_config` |
| `src/ssh-server/sshd_config*` | The sftp path doesn't exist on Debian | `Subsystem sftp internal-sftp` |

## Scripts and shell config

| File | Problem | Fix |
|---|---|---|
| `ca-ssh-gen-sign-hostkeys-with-pass.sh` | Leaves the unencrypted host key behind if `ansible-vault` fails | Delete the work directory on `EXIT` |
| same | Overwrite check tests the private key twice, never the certificate | Check all three files |
| same | `CA_SSH_FORCE_OVERWRITE_HOSTKEYS` is reset before it is read | Remove it; `-F` does the same |
| `ca-ssh-create-local-hostkey.sh`, `add-ssh-key-to-agent-with-passphrase.sh` | Temp files left behind on failure | Clean up on `EXIT` |
| `ca-ssh-add-key-to-agent-from-pass.sh` | Same | Clean up on `EXIT`, but **never delete a file the caller passed with `-f`** |
| `tailscale-pinger.sh` | One host in cooldown skips every later host | `return` instead of `exit` |
| `keys.sh`, `ca-ssh-warn-local-certificates.sh` | Certificates with no end date count as expired | No end date means still valid |
| `get-link-string.sh` | `-n` crashes, and help and code disagree | Follow the help text: letters and digits by default, `-n` for letters only. One `tr` path on all systems |
| `lightroom-add-bw-label.sh` | The file-only filter applies to `.jpg` but not `.JPG` | Group the two name patterns |
| `src/fish/conf.d/20-editor.fish` | `EDITOR`, `VISUAL` and `PAGER` aren't exported | `set -gx` |

## New tests

Use the mock-command pattern from `tests/keys.bats`. Each test must fail before its fix:
- A host in cooldown doesn't stop the next host from being checked.
- A certificate valid forever is accepted by both scripts.
- A failing `ansible-vault` leaves no private key in the temp directory.
- A public key file passed with `-f` still exists afterwards.
- `get-link-string.sh` returns the right length and characters, with and without `-n`.

## Behaviour changes to expect

- **`~/.ssh/config` gets replaced** the next time you run `make shell`. Compare it with `src/ssh/conf/config` first. The repo version also sets `StrictHostKeyChecking yes`, so unknown hosts are refused until you add them with `add-ssh-hostkey.sh`.
- **`make install` on macOS upgrades every Homebrew package**, as it already does for system packages on Linux.
- **`get-link-string.sh` includes digits by default.** On macOS it currently returns letters only.
- **Branch builds now contain branch code** but still push to the same image tag as `main`. PR 3 removes these images.

## Verification

1. `bats tests/` passes locally and in CI.
2. `make -n HOME=/nonexistent shell` lists `ssh/conf/config`.
3. A branch with a deliberately broken Makefile fails the Docker, macOS and FreeBSD jobs.
4. Editing a file in `src/os/` and rerunning `make scripts` updates the installed copy.
5. `make server` works on throwaway Debian and Fedora VMs. With an invalid `sshd_config`, it stops and the running sshd is untouched.


