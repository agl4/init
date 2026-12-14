# Spec 2: replace the nodenv, pyenv, gh and ghq installers with mise

## Context

Four hand-written installers set up developer tools today. They need compiler packages per distro, 18 workflow files and custom architecture mapping, and parts are broken: wrong apt architecture for `gh`, wrong arm64 name for `ghq`, no targets for Slowroll or Raspbian.

[mise](https://mise.jdx.dev) installs all of these tools as prebuilt binaries from one TOML file that Renovate can update. About 800 lines in 30 files go away. Adding a tool becomes a one-line change.

**Depends on PR 1:** bash must load `conf.d` in sorted order. Otherwise Homebrew's `node` or `python` could win over mise.

**Not in scope:** OS packages, dotfiles, sshd, `src/shell` and the base image workflows.

## Decisions

| Topic | Decision | Why |
|---|---|---|
| Installing mise | The `install.sh` attached to a pinned GitHub release | Same method on every OS, with checksums for that version built in. `curl https://mise.run` would float |
| Config location | Repo: `share/mise/config.toml`. Machine: `~/.config/mise/conf.d/init.toml` | Your own `mise use -g` writes to `config.toml`, so `make` never overwrites it. The repo path matches Renovate's default pattern |
| Shell setup | Put the shims directory on `PATH`; no `mise activate` | Same behaviour in shells, scripts and GUI apps. The cost is that mise's per-project `[env]` variables don't load in the shell |
| Versions | Exact pins, no `mise.lock` | Same as today. Add a lockfile if you want checksums for every tool |
| Entry point | One target, `make app-mise`, also run by `make desktop` | The README already says `desktop` installs node and python, but it doesn't |

## Files to add

**`share/mise/config.toml`**
```toml
[tools]
node = "24.21.0"
python = "3.14.8"
uv = "0.13.13"
ruff = "0.17.0"
gh = "2.107.0"
ghq = "1.11.2"

"pypi:bumpversion" = "0.6.0"
"pypi:pipenv" = "2026.12.6"
"pypi:yamllint" = "1.38.0"

"npm:@ansible/ansible-language-server" = "26.6.0"
"npm:bash-language-server" = "5.8.1"
"npm:dockerfile-language-server-nodejs" = "0.15.0"
"npm:dockerlint" = "0.3.9"
"npm:markdownlint-cli" = "0.50.1"
"npm:prettier" = "3.10.3"
"npm:vscode-langservers-extracted" = "4.10.0"
"npm:yaml-language-server" = "2.0.0"
# ~200 downloads a week; mise refuses anything under 1000 unless approved
"npm:remark-language-server" = { version = "3.0.0", allow_low_downloads = true }
```
- Node, Python, uv, ruff, ghq and the pip tools keep today's versions. `gh` and the npm tools are unpinned today, so they get the current release.
- `pypi:pipenv` is written out because mise's short name uses a backend Renovate can't update.
- `prettier` 3.10.3 was published today (2026-12-14). Use the previous release if it is still only days old when this is implemented.

**`make/apps/mise.mk`**
- `MISE_VERSION := 2026.12.8` with a `# renovate:` comment, in the same format as `make/base/fish.mk`.
- `app-mise` runs these steps in order:
  1. Download `install.sh` for that release to a temp file and run it with `MISE_VERSION`, `MISE_INSTALL_PATH=$(PREFIX)/mise` and `MISE_INSTALL_SKIP_IF_EXISTS=1`. It does nothing if that version is already there.
  2. Install the config and the two shell files with the usual `install -m 0600` rules.
  3. Run `mise install`.
  4. macOS only: write the shims path to `/etc/paths.d/mise` for GUI apps such as Emacs.
  5. Clean up the old setup (see Migration).
- `test-app-mise` fails if `mise ls --current --missing` prints anything, or if `node`, `python`, `gh`, `ghq`, `uv`, `ruff` or `prettier` doesn't resolve to the shims directory in **both** bash and fish.
- `gh-login` moves here. See Risks for its one change.

**`share/mise/mise.bash`** and **`share/mise/mise.fish`**, one line each:
```bash
export PATH="$HOME/.local/share/mise/shims:$PATH"
```
```fish
fish_add_path --global --path --move --prepend $HOME/.local/share/mise/shims
```

**`.github/workflows/apps-mise.yml`**
- A Linux matrix over the eight existing GHCR images, plus one macOS job. Each runs `make app-mise`, then `make test-app-mise`.
- Triggered by changes to `share/mise/**`, `make/apps/mise.mk`, `make/base/bash.mk`, `Makefile` or the workflow itself.
- Sets `GITHUB_TOKEN` so downloads don't hit GitHub's anonymous rate limit.

## Files to change

- `Makefile`: replace the four app includes with `make/apps/mise.mk`.
- `docker/*/Dockerfile` (7 files): drop `make pyenv-deps` and `make nodenv-deps`, which no longer exist.
- `renovate.json`: point the custom regex at `mise.mk` instead of `ghq.mk`, and group all mise tools into one PR.
- `README.md`: replace the nodenv and pyenv sections and badges with one `make app-mise` section.

## Files to delete

- `make/apps/{nodenv,pyenv,gh,ghq}.mk`
- `share/app-nodenv/`, `share/app-pyenv/`
- `.github/workflows/apps-{gh,ghq,nodenv,pyenv}*.yml` (14 files)
- `.github/workflows/common-app*.yml` (4 files)

## Migration on existing machines

`make app-mise` removes only what this repo installed and would get in the way:
- `conf.d/nodenv.*` and `conf.d/pyenv.*` for bash and fish
- `~/.local/bin/ghq`, which would otherwise take priority over mise's copy
- `/etc/paths.d/nodenv` and `/etc/paths.d/pyenv` on macOS

It leaves `~/.nodenv`, `~/.pyenv` and any system `gh` package alone. Delete those yourself once you're happy. Anything you added with `npm -g` or `pip install` does **not** carry over.

**Rollback:** revert the commit, delete the `mise.*` shell files and `/etc/paths.d/mise`, then run the old targets. The old tool directories are still there.

## Risks

- **`gh auth setup-git`** probably saves the full, versioned path to `gh`, which would break on the next upgrade. `gh-login` will set the helper to `!gh auth git-credential` instead. Confirm this during implementation. The README instructions change to match.
- **Python tools become isolated.** `pipenv`, `yamllint` and `bumpversion` still work as commands, but can't be imported from the global Python.
- **npm install scripts are off by default** in mise. None of the nine packages has one, but their dependencies weren't checked. CI will show if one needs `allow_builds`.
- **Unsupported:** FreeBSD and 32-bit Raspbian. Neither has working app targets today, and `make server` doesn't use mise.

## Verification

1. `make app-mise && make test-app-mise` passes in a Debian container, then on all CI images and macOS.
2. A second `make app-mise` downloads nothing.
3. On a machine with the old setup, new bash and fish sessions resolve `node`, `python` and `ghq` to mise.
4. Each language server starts: run every npm tool once with `--version` or `--help`.
5. On macOS, Emacs launched from the Dock finds `bash-language-server`.
6. `git grep -nE 'nodenv|pyenv'` finds only the changelog, `.github/workflows/old/` and the cleanup lines.
7. After merge, Renovate's dashboard lists every tool in `config.toml` and `MISE_VERSION`.


