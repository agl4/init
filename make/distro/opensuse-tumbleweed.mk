PACKAGES += gpg2
PACKAGES += pcsc-lite pcsc-ccid rsync git-lfs git-annex
PACKAGES += openssh-server gawk tar man-pages sudo go

.PHONY : opensuse-tumbleweed-upgrade
opensuse-tumbleweed-upgrade :
	@sudo zypper update -y

.PHONY : opensuse-tumbleweed-install
opensuse-tumbleweed-install :
	-@sudo zypper -n rm $(PACKAGES_REMOVE)
	@sudo zypper -n dup ; sudo zypper -n rm busybox-gawk ; sudo zypper install -y $(PACKAGES)

.PHONY : opensuse-tumbleweed-postinstall
opensuse-tumbleweed-postinstall :
	@sudo systemctl enable pcscd
	@sudo systemctl start pcscd

INSTALL_TARGETS += opensuse-tumbleweed-upgrade
INSTALL_TARGETS += opensuse-tumbleweed-install

ifndef INSIDE_DOCKER
INSTALL_TARGETS += opensuse-tumbleweed-postinstall
endif
