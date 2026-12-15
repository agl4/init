PACKAGES += gnupg-pkcs11-scd gnupg2
PACKAGES += pcsc-lite pcsc-lite-ccid rsync git-lfs git-annex
PACKAGES += openssh-server golang

.PHONY : fedora-upgrade
fedora-upgrade :
	@sudo dnf upgrade -y

.PHONY : fedora-install
fedora-install :
	-@sudo dnf remove -y $(PACKAGES_REMOVE)
	@sudo dnf install -y $(PACKAGES)

.PHONY : fedora-postinstall
fedora-postinstall :
	@sudo systemctl enable pcscd
	@sudo systemctl start pcscd

INSTALL_TARGETS += fedora-upgrade
INSTALL_TARGETS += fedora-install

ifndef INSIDE_DOCKER
INSTALL_TARGETS += fedora-postinstall
endif
