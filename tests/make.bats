#!/usr/bin/env bats

# bats removes BATS_TEST_TMPDIR itself
setup() {
    export HOME="$BATS_TEST_TMPDIR/home"
    export LOG="$BATS_TEST_TMPDIR/calls.log"
    mkdir "$HOME" "$BATS_TEST_TMPDIR/mocks" "$BATS_TEST_TMPDIR/etc"
    unset XDG_CONFIG_HOME PREFIX GITHUB_ACTIONS
    # Logs instead of running anything. SSHD_STATUS is the result of sshd -t
    cat <<'EOF' > "$BATS_TEST_TMPDIR/mocks/sudo"
#!/bin/bash
echo "$*" >> "$LOG"
case "$*" in *"sshd -t"*) exit "${SSHD_STATUS:-0}" ;; esac
EOF
    chmod +x "$BATS_TEST_TMPDIR/mocks/sudo"
    export PATH="$BATS_TEST_TMPDIR/mocks:$PATH"
}

ssh_server() {
    make ssh-server OS=Linux SSH_TARGET="$BATS_TEST_TMPDIR/etc" "$@"
}

@test "make shell installs the SSH config" {
    run make -n shell
    [[ "$output" == *"ssh/conf/config"* ]]
}

@test "make ssh backs up an existing config, and a rerun keeps the backup" {
    mkdir "$HOME/.ssh"
    echo "Host mine" > "$HOME/.ssh/config"
    touch -t 200001010000 "$HOME/.ssh/config"
    make ssh
    cmp src/ssh/conf/config "$HOME/.ssh/config"
    touch -t 200001010000 "$HOME/.ssh/config"
    make ssh
    grep -q "Host mine" "$HOME/.ssh/"config?*
}

@test "make bash replaces the old loader in place, once" {
    printf 'before\nwhile read -r BASHRC ; do source "$BASHRC" ; done < <(find x)\nafter\n' > "$HOME/.bashrc"
    make bash
    make bash
    [ "$(wc -l < "$HOME/.bashrc")" -eq 3 ]
    [[ "$(sed -n 2p "$HOME/.bashrc")" == "for BASHRC in "* ]]
}

@test "the bash loader sources conf.d in order" {
    mkdir -p "$HOME/.config/bash/conf.d"
    for i in 30 10 20; do echo "echo $i" > "$HOME/.config/bash/conf.d/$i.bash"; done
    make insert_bashrc_loader
    make insert_bashrc_loader
    [ "$(wc -l < "$HOME/.bashrc")" -eq 1 ]
    [ "$(bash "$HOME/.bashrc" | xargs)" = "10 20 30" ]
}

@test "make scripts updates only the installed copies that are out of date" {
    make scripts OS=Linux
    touch -t 200001010000 "$HOME/.local/bin/dark.sh"
    run make -n scripts OS=Linux
    [[ "$output" == *"src/os/Linux/dark.sh"* ]]
    [[ "$output" != *"gnome-swap-keyboard.sh"* ]]
    [[ "$output" != *"src/shell/"* ]]
}

@test "make ssh-server stops before installing an invalid sshd_config" {
    SSHD_STATUS=1 run ssh_server DISTRIBUTION=debian
    [ "$status" -ne 0 ]
    grep -q "sshd -t" "$LOG"
    [ -z "$(grep -E "install .*/sshd_config|systemctl" "$LOG")" ]
}

@test "make ssh-server uses the distribution's service name" {
    for d in debian ubuntu raspbian; do ssh_server DISTRIBUTION=$d; done
    [ "$(grep -c "systemctl restart ssh$" "$LOG")" -eq 3 ]
    for d in fedora opensuse-tumbleweed; do ssh_server DISTRIBUTION=$d; done
    [ "$(grep -c "systemctl restart sshd$" "$LOG")" -eq 2 ]
}

@test "make ssh-server installs the CI config as sshd_config" {
    GITHUB_ACTIONS=true ssh_server DISTRIBUTION=ubuntu
    grep -q "sshd_config_github_actions $BATS_TEST_TMPDIR/etc/sshd_config$" "$LOG"
}

# mise_mock VERSION: a mise that reports VERSION and logs everything else
mise_mock() {
    mkdir -p "$HOME/.local/bin"
    printf '#!/bin/bash\n[ "$1" = version ] && { echo "%s linux-x64" ; exit ; }\necho "mise $*" >> "$LOG"\n' "$1" > "$HOME/.local/bin/mise"
    chmod +x "$HOME/.local/bin/mise"
}

@test "make app-mise keeps a current mise and removes the old nodenv, pyenv and ghq setup" {
    mise_mock "$(sed -n 's/^MISE_VERSION := //p' make/apps/mise.mk)"
    printf '#!/bin/bash\necho "curl $*" >> "$LOG"\nexit 1\n' > "$BATS_TEST_TMPDIR/mocks/curl"
    chmod +x "$BATS_TEST_TMPDIR/mocks/curl"
    mkdir -p "$HOME/.config/bash/conf.d" "$HOME/.config/fish/conf.d"
    touch "$HOME/.config/bash/conf.d/"{nodenv,pyenv}.bash "$HOME/.config/fish/conf.d/"{nodenv,pyenv}.fish "$HOME/.local/bin/ghq"
    make app-mise OS=Linux
    [ -z "$(grep "^curl" "$LOG")" ]
    grep -q "^mise install$" "$LOG"
    [ -f "$HOME/.config/mise/conf.d/init.toml" ]
    [ -f "$HOME/.config/bash/conf.d/mise.bash" ]
    [ -f "$HOME/.config/fish/conf.d/mise.fish" ]
    [ -z "$(ls "$HOME/.config/bash/conf.d" "$HOME/.config/fish/conf.d" | grep -E 'nodenv|pyenv')" ]
    [ ! -e "$HOME/.local/bin/ghq" ]
}

@test "make mise-migrate removes the old universal fish variables, and nothing else" {
    command -v fish > /dev/null || skip "fish is not installed"
    fish -c 'set -Ux PYENV_ROOT $HOME/.pyenv ; set -U fish_user_paths $HOME/.pyenv/bin /mine $HOME/.nodenv/bin'
    make mise-migrate OS=Linux
    [ "$(fish -c 'set -q -U PYENV_ROOT ; echo $status ; echo $fish_user_paths')" = "$(printf '1\n/mine')" ]
    # A second run must not fail when there is nothing left to remove
    make mise-migrate OS=Linux
}

@test "make app-mise runs the pinned installer when mise is another version" {
    mise_mock 2020.1.1
    # Saves an install.sh that logs what it was asked to install
    cat <<'MOCK' > "$BATS_TEST_TMPDIR/mocks/curl"
#!/bin/bash
echo "curl $*" >> "$LOG"
while [ $# -gt 0 ] ; do [ "$1" = -o ] && out=$2 ; shift ; done
echo 'echo "install.sh $MISE_VERSION $MISE_INSTALL_PATH" >> "$LOG"' > "$out"
MOCK
    chmod +x "$BATS_TEST_TMPDIR/mocks/curl"
    make app-mise OS=Linux
    version=$(sed -n 's/^MISE_VERSION := //p' make/apps/mise.mk)
    grep -q "releases/download/v$version/install.sh" "$LOG"
    grep -q "^install.sh $version $HOME/.local/bin/mise$" "$LOG"
}
