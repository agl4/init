#!/usr/bin/env bats

# bats removes BATS_TEST_TMPDIR itself
setup() {
    T="$BATS_TEST_TMPDIR"
    export T HOME="$T/home"
    mkdir -p "$HOME/.ssh" "$T/mocks" "$T/tmp"
    export PATH="$T/mocks:$PATH"
    unset CA_PUBKEY_PATH
    # macOS mktemp ignores TMPDIR, so send every temp file to $T/tmp here
    mock mktemp 'exec /usr/bin/mktemp "$@" "$T/tmp/XXXXXX"'
}

mock() {
    printf '#!/bin/bash\n%s\n' "$2" > "$T/mocks/$1"
    chmod +x "$T/mocks/$1"
}

# cert NAME VALIDITY
cert() {
    [ -f "$T/ca" ] || ssh-keygen -q -t ed25519 -N '' -f "$T/ca"
    ssh-keygen -q -t ed25519 -N '' -f "$HOME/.ssh/$1"
    ssh-keygen -q -s "$T/ca" -I test -n test -V "$2" "$HOME/.ssh/$1.pub"
}

@test "tailscale-pinger.sh checks the next host when one is in cooldown" {
    sed "s|/dev/shm|$T|" src/shell/tailscale-pinger.sh > "$T/pinger.sh"
    touch "$T/tailscale-pinger-cooldown-one" "$T/pinger.conf"
    # touch -d "59 minutes ago" only works with GNU touch
    mock touch '[ "$1" = -d ] && exec /usr/bin/touch -t 200001010000 "$3"; exec /usr/bin/touch "$@"'
    mock tailscale 'echo "$*" >> "$T/calls.log"'
    mock jq 'echo true'
    run bash "$T/pinger.sh" -c "$T/pinger.conf" -t one -t two
    [ "$status" -eq 0 ]
    grep -q "ping .* two$" "$T/calls.log"
    [ -z "$(grep "ping .* one$" "$T/calls.log")" ]
}

@test "keys.sh accepts certificates without an end date, rejects expired ones" {
    cp src/shell/keys.sh "$T/"
    printf '#!/bin/bash\necho added\n' > "$T/add-ssh-key-to-agent-with-passphrase.sh"
    chmod +x "$T/add-ssh-key-to-agent-with-passphrase.sh"
    cert forever always:forever
    cert after 20200101:forever
    cert before always:20200101
    cert future always:20990101
    for i in forever after future; do
        run bash "$T/keys.sh" $i
        echo "$i: $output"
        [ "$output" = added ]
    done
    run bash "$T/keys.sh" before
    [ "$status" -eq 1 ]
}

@test "ca-ssh-warn-local-certificates.sh warns only about certificates that end" {
    cert forever always:forever
    cert after 20200101:forever
    cert before always:20200101
    run bash src/shell/ca-ssh-warn-local-certificates.sh
    echo "$output"
    [[ "$output" != *"/forever-cert.pub"* ]]
    [[ "$output" != *"/after-cert.pub"* ]]
    [[ "$output" == *"expired: 2020-01-01T00:00:00 - $HOME/.ssh/before-cert.pub"* ]]
}

@test "a failing ansible-vault leaves no private key behind" {
    mock ansible-vault 'echo "$2" > "$T/vaulted"; exit 1'
    run bash src/shell/ca-ssh-gen-sign-hostkeys-with-pass.sh -I host -o "$T/out" -P "$T/ca.pub"
    [ "$status" -ne 0 ]
    [[ "$(cat "$T/vaulted")" == "$T/tmp/"* ]]
    [ -z "$(ls -A "$T/tmp")" ]
}

@test "ca-ssh-gen-sign-hostkeys-with-pass.sh does not overwrite a certificate" {
    mock ansible-vault 'exit 1'
    mkdir -p "$T/out/host/ssh_hostkey"
    touch "$T/out/host/ssh_hostkey/ssh_hostkey_cert"
    run bash src/shell/ca-ssh-gen-sign-hostkeys-with-pass.sh -I host -o "$T/out" -P "$T/ca.pub"
    [ "$status" -ne 0 ]
    [[ "$output" == *"ssh_hostkey_cert"*"use -F"* ]]
}

@test "ca-ssh-add-key-to-agent-from-pass.sh keeps the file passed with -f, even when interrupted" {
    mock gopass 'echo key'
    mock ssh-add 'kill -HUP $PPID'
    run bash src/shell/ca-ssh-add-key-to-agent-from-pass.sh -p ca-ssh/test -f "$T/ca.pub"
    [ "$(cat "$T/ca.pub")" = key ]
}

@test "ca-ssh-add-key-to-agent-from-pass.sh removes its own temp file" {
    mock gopass 'echo key'
    mock ssh-add 'exit 1'
    run bash src/shell/ca-ssh-add-key-to-agent-from-pass.sh -p ca-ssh/test
    [ "$status" -ne 0 ]
    [ -z "$(ls -A "$T/tmp")" ]
}

@test "add-ssh-key-to-agent-with-passphrase.sh cleans up when ssh-add fails" {
    touch "$T/key"
    mock ssh-add 'exit 1'
    run bash src/shell/add-ssh-key-to-agent-with-passphrase.sh -p x -k "$T/key"
    [ "$status" -ne 0 ]
    [ -z "$(ls -A "$T/tmp")" ]
}

@test "ca-ssh-create-local-hostkey.sh cleans up when the CA key can't be added" {
    mock ca-ssh-add-key-to-agent-from-pass.sh 'exit 1'
    run bash src/shell/ca-ssh-create-local-hostkey.sh -C test
    [ "$status" -ne 0 ]
    [ -z "$(ls -A "$T/tmp")" ]
}

@test "get-link-string.sh uses letters and digits, and only letters with -n" {
    run bash src/shell/get-link-string.sh
    [[ "$output" =~ ^L-[A-Z0-9]{4}$ ]]
    run bash src/shell/get-link-string.sh -l 200 -p X
    [[ "$output" =~ ^X[A-Z0-9]{200}$ ]]
    [[ "$output" =~ [0-9] ]]
    run bash src/shell/get-link-string.sh -n -l 200 -p X
    [ "$status" -eq 0 ]
    [[ "$output" =~ ^X[A-Z]{200}$ ]]
}

@test "lightroom-add-bw-label.sh ignores directories named like pictures" {
    mkdir -p "$T/pics/dir.JPG"
    touch "$T/pics/a.JPG" "$T/pics/b.jpg"
    mock exiftool ''
    run bash src/shell/lightroom-add-bw-label.sh -d "$T/pics"
    [[ "$output" == *"a.JPG"* ]]
    [[ "$output" == *"b.jpg"* ]]
    [[ "$output" != *"dir.JPG"* ]]
}
