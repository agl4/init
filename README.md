# Init

[![CI](https://github.com/agl4/init/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/agl4/init/actions/workflows/ci.yml)

This code installs some basic tools and make some initial configuration to my
working environments.

Supports:

| Distribution/OS                          | `make desktop` | `make server` |
|------------------------------------------|----------------|---------------|
| macOS                                    | *              |               |
| Debian `13`                              | *              | *             |
| Ubuntu `24.04`, `26.04`, latest release  | *              | *             |
| Fedora `46`                              | *              | *             |
| openSUSE Tumbleweed                      | *              | *             |
| openSUSE Leap                            | *              | *             |
| openSUSE Slowroll                        | *              | *             |
| FreeBSD                                  |                | *             |
| Raspbian                                 |                | *             |

CI tests every row except Slowroll and Raspbian, plus the Ubuntu development release.

## Prerequisites

Run [`bootstrap.sh`](./bootstrap.sh), which installs the dependencies.

```shell
curl -fsSL https://raw.githubusercontent.com/agl4/init/refs/heads/main/bootstrap.sh | sh
```

## Install

To clone the repository run the following:

```shell
git clone https://github.com/agl4/init
```

### Desktop environment

To configure a full environment, use:

```shell
make desktop
```

### Server environment

The server environment contains the same base package set, shell configuration and scripts, but also configures `sshd`. To install, use:

```shell
make server
```

## GitHub authentication

Install `gh` with `make app-gh`, then log in and let git use it over HTTPS:

```shell
make gh-login
```

## Targets

| Target            | What it does                                                                 |
|-------------------|------------------------------------------------------------------------------|
| `make install`    | Installs the base packages                                                   |
| `make shell`      | Installs the shell, git, GnuPG, SSH and tmux configuration, and the scripts  |
| `make desktop`    | `install` and `shell`, plus the desktop settings                             |
| `make server`     | `install` and `shell`, plus the `sshd` configuration                         |
| `make app-nodenv` | Installs Node.js with [`nodenv`](https://github.com/nodenv/nodenv)           |
| `make app-pyenv`  | Installs Python with [`pyenv`](https://github.com/pyenv/pyenv)               |
| `make app-gh`     | Installs the GitHub CLI, [`gh`](https://cli.github.com)                      |
| `make app-ghq`    | Installs [`ghq`](https://github.com/x-motemen/ghq)                           |
| `make gh-login`   | Logs in to GitHub with `gh` and sets it up for git                           |
| `make test-shell` | Runs the shell tests                                                         |

## Testing

To run the shell tests locally, ensure `bats` is installed and run:

```shell
make test-shell
```
