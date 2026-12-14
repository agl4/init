# Init

[![CI](https://github.com/agl4/init/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/agl4/init/actions/workflows/ci.yml)

This code installs some basic tools and make some initial configuration to my
working environments.

Supports:

| Distribution/OS    \    Targets: | `make desktop` | `make server` |
|----------------------------------|----------------|---------------|
| macOS                            | *              |               |
| Ubuntu `24.04`, `26.04`             | *              | *             |
| Fedora `43`-`44`                 | *              | *             |
| openSUSE Tumbleweed              | *              | *             |
| openSUSE Leap `16`               | *              | *             |
| FreeBSD `15`                     |                | *             |
| Raspbian                         |                | *             |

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

To authenticate git over HTTPS with GitHub use:

```shell
gh auth login -p https
```

Also setup `gh` authentication to `.gitconfig`:

```shell
gh auth setup-git
```
## Targets

|               | `make desktop` | `make server` |
|---------------|----------------|---------------|
| `make base`   | *              | *             |
| `make nodenv` | *              |               |
| `make pyenv`  | *              |               |
| `make server` |                | *             |

### `make base`

To install the base packages and setup shell use `make base`. This target is supported on all operating systems.

### `make nodenv`

To install a Node.js environment using [`nodenv`](https://github.com/nodenv/nodenv), use `make nodenv`

### `make pyenv`

To install a Python environment using [`pyenv`](https://github.com/pyenv/pyenv) use `make pyenv`.

## Testing

To run the shell tests locally, ensure `bats` is installed and run:

```shell
make test-shell
```
