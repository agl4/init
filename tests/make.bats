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

@test "SSH key exchange prefers post-quantum and falls back to curve25519" {
    for f in src/ssh/conf/config src/ssh-server/sshd_config; do
        # Resolved by the installed OpenSSH, so this also fails on unknown names
        kex="$(ssh -F none -G -o "$(grep ^KexAlgorithms "$f")" host | grep -i '^kexalgorithms ')"
        echo "$f: $kex"
        [[ "$kex" =~ ^kexalgorithms\ (mlkem768|sntrup761)x25519 ]]
        [[ "$kex" == *",curve25519-sha256"* ]]
        [[ "$kex" != *"nistp"* && "$kex" != *"sha1"* && "$kex" != *"group14"* ]]
    done
}
