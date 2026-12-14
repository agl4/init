#!/usr/bin/env bash
#
# Adds ssh key to agent
#
# Wrapper script over more complicated key management tools.
#

set -eu

_help() {
    cat <<EOF
Usage: $0 [key_name]

Adds ssh key to agent. If no key_name is provided, lists keys in agent.

Example:
  $0 github
EOF
}

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
    _help
    exit 0
fi

name="$*"

if [ -z "$name" ] ; then
    ssh-add -l
    exit 0
fi

file_ssh_key_prefix="${HOME}/.ssh"
current_path="$(dirname "$0")"
cert_name="${file_ssh_key_prefix}/${name}-cert.pub"

if [ "$(basename "$0")" = "keys_week" ] ; then
    # 7 days in seconds
    _timeout=604800
else
    _timeout=28800
fi

_add(){
    "${current_path}/add-ssh-key-to-agent-with-passphrase.sh" \
        -p "local/ssh/${name}/passphrase" \
        -t "$_timeout" \
        -k "${file_ssh_key_prefix}/${name}"
}

_show_sign_error(){
cat <<EOF
Key certificate expired, not adding.

You can sign it with the below command:

ca-ssh-sign-user-pubkey-with-pass.sh -f ${file_ssh_key_prefix}/${name}

EOF
exit 1
}

if [ -f "$cert_name" ] ; then
    # "forever", "after X", "before Y" or "from X to Y". "forever" sorts after any date
    pubkey_valid=$(ssh-keygen -Lf "$cert_name" | awk '$1 == "Valid:" {print ($2 == "after" ? "forever" : $NF)}')
    now="$(date +%Y-%m-%dT%H:%M:%S)"
    if [[ "$pubkey_valid" < "$now" ]] ; then
        _show_sign_error
    else
        _add
    fi
else
    _add
fi
