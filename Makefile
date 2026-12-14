#
# Source for configs:
#
# - https://makefiletutorial.com/#makefile-cookbook
# - https://lunarwatcher.github.io/posts/2024/01/06/how-to-set-up-a-makefile-for-managing-dotfiles-and-system-configurations.html
# - https://polothy.github.io/post/2018-10-09-makefile-dotfiles/
# - https://github.com/masasam/dotfiles/blob/master/Makefile
#

XDG_CONFIG_HOME ?= $(HOME)/.config
SRCDIR := ./src
PREFIX ?= ${HOME}/.local/bin
GOPATH := ${HOME}/go
export PATH := ${PREFIX}:$(PATH)

OS := $(shell uname -s)

ifeq ($(OS),FreeBSD)
SHELL := /usr/local/bin/bash
else
SHELL := /bin/bash
endif

ARCHITECTURE := $(shell uname -m)
ifeq ($(OS),Linux)
DISTRIBUTION := $(shell source /etc/os-release && echo "$$ID")
VERSION_CODENAME := $(shell source /etc/os-release && echo "$$VERSION_CODENAME")
endif

# INSIDE_DOCKER := $(or $(and $(wildcard /.dockerenv),1),0)
ifneq ($(wildcard /.dockerenv),)
    # .dockerenv file exists
    INSIDE_DOCKER := 1
else
    # .dockerenv file does not exist
    # INSIDE_DOCKER remains undefined
endif

HOST := $(shell hostname)
# Debug information
$(info -- Running on host.........: $(HOST))
$(info -- Detected OS.............: $(OS))
$(info -- Detected distribution...: $(DISTRIBUTION))
$(info -- Version codename .......: $(VERSION_CODENAME))
$(info -- Architecture ...........: $(ARCHITECTURE))
$(info -- Inside docker ..........: $(INSIDE_DOCKER))

# Target definitions
INSTALL_TARGETS :=
SERVER_TARGETS :=
DESKTOP_TARGETS :=
SHELL_TARGETS :=

# Default configuration
PACKAGES = curl fish git tmux bash
PACKAGES_REMOVE = pass pass-otp
BASH_PREFIX := $(XDG_CONFIG_HOME)/bash/
FISH_PREFIX := $(XDG_CONFIG_HOME)/fish/

# Include files:
-include make/os/$(OS).mk
-include make/distro/$(DISTRIBUTION).mk
include make/base/fish.mk
include make/base/bash.mk
include make/base/git.mk
include make/base/gpg.mk
include make/base/scripts.mk
include make/base/ssh.mk
include make/base/tmux.mk
include make/base/kde.mk
include make/server/ssh-server.mk

# Include apps
include make/apps/nodenv.mk
include make/apps/pyenv.mk
include make/apps/gh.mk
include make/apps/ghq.mk
include make/apps/age.mk
include make/apps/cosign.mk
include make/apps/sops.mk

.PHONY : directories
directories:
	@install -d -m 0700 "${HOME}/src"
	@install -d -m 0700 "${HOME}/tmp"

.PHONY : base server desktop install
shell : directories $(SHELL_TARGETS)
install : directories $(INSTALL_TARGETS)
server  : install shell $(SERVER_TARGETS)
desktop : install shell $(DESKTOP_TARGETS)

.PHONY : test-shell
test-shell:
	@bats tests/keys.bats tests/ca-ssh-sign.bats
