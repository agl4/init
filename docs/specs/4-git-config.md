# Spec 4: git settings in a real config file

## Context

`make/base/git.mk` runs about 45 `git config` commands on every `make shell`. They are harder to read and change than a config file, and each run overwrites anything set differently on the machine.

**Depends on:** nothing. It can be done before or after PR 2 and PR 3.

**Not in scope:** changing any setting.

## Change

Replace the `git config` commands in `make/base/git.mk` with `src/git/config`, installed as `~/.config/git/init.config`.

- `~/.config/git/config` loads it through an `[include]` at the **top**, so anything set on the machine itself wins.
- **First run only:** back up `~/.config/git/config`, remove the keys the new file defines, then add the include. Without this, old values would hide later changes from the repo. Other keys and includes stay.
- `ghq.root` stays a `git config` command, because it can hold extra machine-specific paths.

**Watch out:** the first run removes *all* values of those keys, including any extra `credential.helper` you added by hand. They remain in the backup.

**Two details to get right:**
- `git config` writes to the end of the file, so the include has to be written to the top directly.
- The config file can't use `${HOME}` as the Makefile does. Write the pass helper as `!~/.local/bin/git-credential-helper-pass.sh`; git runs it through a shell, which expands `~`.

**After the first run:** run `make gh-login` again if you use it, because its GitHub credential helper is one of the removed keys.

## Verification

1. `git config --list` gives the same effective settings before and after on a machine with existing config. A second `make git` changes nothing.
2. A setting added by hand to `~/.config/git/config` overrides the repo's value and survives `make git`.
