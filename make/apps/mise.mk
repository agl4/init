# renovate: datasource=github-releases depName=jdx/mise versioning=semver registryUrl=https://github.com
MISE_VERSION := 2026.12.19

MISE := $(PREFIX)/mise
MISE_SRC := share/mise
MISE_SHIMS := $(HOME)/.local/share/mise/shims
# In conf.d, so make never overwrites what `mise use -g` writes to config.toml
MISE_CONFIG := $(XDG_CONFIG_HOME)/mise/conf.d/init.toml
# test-app-mise checks that these resolve to the shims in bash and fish
MISE_TOOLS := node python gh ghq uv ruff prettier

# The release's install.sh has that release's checksums built in
.PHONY : mise-install
mise-install :
	@if [ "$$("$(MISE)" version 2>/dev/null | head -n1 | cut -d' ' -f1)" != "$(MISE_VERSION)" ] ; then \
		tmp=$$(mktemp) && trap 'rm -f "$$tmp"' EXIT && \
		curl -fsSL "https://github.com/jdx/mise/releases/download/v$(MISE_VERSION)/install.sh" -o "$$tmp" && \
		MISE_VERSION=$(MISE_VERSION) MISE_INSTALL_PATH="$(MISE)" MISE_INSTALL_SKIP_IF_EXISTS=1 MISE_INSTALL_HELP=0 sh "$$tmp" ; \
	fi

$(MISE_CONFIG) : $(MISE_SRC)/config.toml
	@install -m 0700 -d -v $(dir $@)
	@install -m 0600 -v $< $@

$(BASH_PREFIX)/conf.d/mise.bash : $(MISE_SRC)/mise.bash
	@install -m 0700 -d -v $(dir $@)
	@install -m 0600 -v $< $@

$(FISH_PREFIX)/conf.d/mise.fish : $(MISE_SRC)/mise.fish
	@install -m 0700 -d -v $(dir $@)
	@install -m 0600 -v $< $@

# For GUI applications such as Emacs
/etc/paths.d/mise :
	@echo "$(MISE_SHIMS)" | sudo tee $@ > /dev/null
	@sudo chmod 0644 $@

# Removes only what the old nodenv, pyenv and ghq targets installed and would
# get in the way. ~/.nodenv and ~/.pyenv stay until you delete them
.PHONY : mise-migrate
mise-migrate :
	@rm -f -v $(BASH_PREFIX)/conf.d/nodenv.bash $(BASH_PREFIX)/conf.d/pyenv.bash \
		$(FISH_PREFIX)/conf.d/nodenv.fish $(FISH_PREFIX)/conf.d/pyenv.fish \
		$(PREFIX)/ghq
	@! command -v fish > /dev/null || fish -c 'set -e -U PYENV_ROOT ; \
		set -q -U fish_user_paths && set -U fish_user_paths (string match -v -- $$HOME/.pyenv/bin $$fish_user_paths | string match -v -- $$HOME/.nodenv/bin) ; true'
ifeq ($(OS),Darwin)
	@if [ -e /etc/paths.d/nodenv ] || [ -e /etc/paths.d/pyenv ] ; then \
		sudo rm -f -v /etc/paths.d/nodenv /etc/paths.d/pyenv ; \
	fi
endif

MISE_TARGETS := mise-install $(MISE_CONFIG) $(BASH_PREFIX)/conf.d/mise.bash $(FISH_PREFIX)/conf.d/mise.fish
ifeq ($(OS),Darwin)
MISE_TARGETS += /etc/paths.d/mise
endif

.PHONY : app-mise
app-mise : $(MISE_TARGETS)
	@"$(MISE)" install
	@$(MAKE) --no-print-directory mise-migrate

# bash -i, because a stock .bashrc returns early in non-interactive shells
.PHONY : test-app-mise
test-app-mise :
	@missing=$$("$(MISE)" ls --current --missing --no-header) && [ -z "$$missing" ] || { echo "Missing: $$missing" ; exit 1 ; }
	@bash -ic 'for t in $(MISE_TOOLS) ; do [ "$$(command -v $$t)" = "$(MISE_SHIMS)/$$t" ] || { echo "bash: $$t is $$(command -v $$t)" ; exit 1 ; } ; done' 2>/dev/null
	@fish -c 'for t in $(MISE_TOOLS) ; test (command -v $$t) = "$(MISE_SHIMS)/$$t" ; or begin ; echo "fish: $$t is "(command -v $$t) ; exit 1 ; end ; end'
	@echo "Testing successful."

# Not gh auth setup-git: it saves gh's own path, which mise versions
.PHONY : gh-login
gh-login :
	@"$(MISE_SHIMS)/gh" auth login
	@git config --global --replace-all credential.https://github.com.helper ''
	@git config --global --add credential.https://github.com.helper '!gh auth git-credential'

DESKTOP_TARGETS += app-mise
