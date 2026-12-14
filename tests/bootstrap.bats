#!/usr/bin/env bats

setup() {
    TEST_DIR="$(mktemp -d)"
    MOCK_DIR="$TEST_DIR/mocks"
    mkdir "$MOCK_DIR" "$TEST_DIR/checkout" "$TEST_DIR/tmp"
    export LOG="$TEST_DIR/calls.log"
    export CLONE_DIR="$TEST_DIR/tmp/clone"

    printf '#!/bin/bash\necho Darwin\n' > "$MOCK_DIR/uname"
    printf '#!/bin/bash\n' > "$MOCK_DIR/xcode-select"
    printf '#!/bin/bash\nmkdir "$CLONE_DIR" && echo "$CLONE_DIR"\n' > "$MOCK_DIR/mktemp"
    printf '#!/bin/bash\necho "git $*" >> "$LOG"\n' > "$MOCK_DIR/git"
    printf '#!/bin/bash\necho "make $* in $(basename "$PWD")" >> "$LOG"\nexit "${MAKE_STATUS:-0}"\n' > "$MOCK_DIR/make"
    chmod +x "$MOCK_DIR/"*
    export PATH="$MOCK_DIR:$PATH"
    unset BRANCH BOOTSTRAP_BRANCH BOOTSTRAP_DIR
}

teardown() {
    rm -rf "$TEST_DIR"
}

@test "bootstrap.sh clones main by default and removes the clone" {
    run sh bootstrap.sh
    [ "$status" -eq 0 ]
    grep -q -- "clone -b main " "$LOG"
    grep -q "make shell in clone" "$LOG"
    [ ! -e "$CLONE_DIR" ]
}

@test "bootstrap.sh prefers BOOTSTRAP_BRANCH, then BRANCH" {
    BRANCH=two run sh bootstrap.sh
    grep -q -- "clone -b two " "$LOG"
    BOOTSTRAP_BRANCH=one BRANCH=two run sh bootstrap.sh
    grep -q -- "clone -b one " "$LOG"
}

@test "bootstrap.sh fails and removes the clone when make fails" {
    MAKE_STATUS=3 run sh bootstrap.sh
    [ "$status" -eq 3 ]
    [ ! -e "$CLONE_DIR" ]
}

@test "bootstrap.sh uses BOOTSTRAP_DIR without cloning or deleting it" {
    BOOTSTRAP_DIR="$TEST_DIR/checkout" run sh bootstrap.sh
    [ "$status" -eq 0 ]
    grep -q "make install in checkout" "$LOG"
    [ -z "$(grep "^git" "$LOG")" ]
    [ -d "$TEST_DIR/checkout" ]
}
