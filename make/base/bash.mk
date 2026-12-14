# Directories
BASH_DIR_SRC := $(SRCDIR)/bash/conf.d/
BASH_FILES := $(wildcard ${BASH_DIR_SRC}/*)

ifeq ($(wildcard ${HOME}/.bashrc.user),)
BASHRC := ${HOME}/.bashrc
else
BASHRC := ${HOME}/.bashrc.user
endif

$(BASH_PREFIX)/conf.d/%: $(BASH_DIR_SRC)/%
	@install -m 0700 -d -v $(dir $@)
	@install -m 0600 -v $< $@

.PHONY : bash_install
bash_install : $(addprefix $(BASH_PREFIX)/conf.d/, $(patsubst ${BASH_DIR_SRC}/%,%,${BASH_FILES}))
	@install -m 0700 -d -v ${BASH_PREFIX}/conf.d

# The glob expands in sorted order
BASH_LOADER := for BASHRC in "$(BASH_PREFIX)/conf.d"/*.bash ; do source "$$BASHRC" ; done

# Replaces the old, unsorted loader in place. No sed -i, because .bashrc may be a symlink
.PHONY : insert_bashrc_loader
insert_bashrc_loader :
	@if grep -q '^while read -r BASHRC' ${BASHRC} 2>/dev/null ; then \
		new=$$(sed 's|^while read -r BASHRC.*|$(BASH_LOADER)|' ${BASHRC}) && \
		printf '%s\n' "$$new" > ${BASHRC} ; \
	elif ! grep -q '^for BASHRC in' ${BASHRC} 2>/dev/null ; then \
		echo '$(BASH_LOADER)' >> ${BASHRC} ; \
	fi

# Main target to install fish and update Fisher
.PHONY : bash
bash : bash_install insert_bashrc_loader

# Common and help targets
SHELL_TARGETS += bash
