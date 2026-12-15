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

## Targets

| Target            | What it does                                                                 |
|-------------------|------------------------------------------------------------------------------|
| `make install`    | Installs the base packages                                                   |
| `make shell`      | Installs the shell, git, GnuPG, SSH and tmux configuration, and the scripts  |
| `make desktop`    | `install` and `shell`, plus the desktop settings                             |
| `make server`     | `install` and `shell`, plus the `sshd` configuration                         |
| `make app-mise`   | Installs the developer tools with [mise](https://mise.jdx.dev)               |
| `make gh-login`   | Logs in to GitHub with `gh` and lets git use it                              |
| `make test-shell` | Runs the shell tests                                                         |

### `make app-mise`

Installs mise and the tools pinned in [`share/mise/config.toml`](./share/mise/config.toml): Node.js, Python, `gh`, `ghq`, `uv`, `ruff`, and the language servers and linters. `make desktop` runs it too. Not supported on FreeBSD or 32-bit Raspbian.

The tools are on `PATH` through mise's shims directory, in shells, scripts and, on macOS, GUI apps. Add your own tools with `mise use -g`: they go to `~/.config/mise/config.toml`, which `make` never touches.

To log in to GitHub and let git use `gh` over HTTPS, run `make gh-login` afterwards.

Coming from the old `app-nodenv`, `app-pyenv` or `app-ghq` targets, `make app-mise` removes their shell setup and `~/.local/bin/ghq`. It leaves `~/.nodenv` and `~/.pyenv` alone, so delete those yourself once you are happy. Packages added with `npm -g` or `pip install` do not carry over.

## Testing

To run the shell tests locally, ensure `bats` is installed and run:

```shell
make test-shell
```
