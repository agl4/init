PACKAGES += rsync sudo
PACKAGES += python ca_root_nss smartmontools

.PHONY : freebsd-pkg-update
freebsd-pkg-update :
	@pkg update -f

.PHONY : freebsd-pkg-upgrade
freebsd-pkg-upgrade :
	@export ASSUME_ALWAYS_YES=YES ; pkg upgrade -y
	# @export PAGER=cat ; freebsd-update fetch install --not-running-from-cron

.PHONY : freebsd-base
freebsd-base : freebsd-pkg-update
	-@pkg delete -y $(PACKAGES_REMOVE)
	@pkg install -y $(PACKAGES)

INSTALL_TARGETS += freebsd-pkg-update
INSTALL_TARGETS += freebsd-pkg-upgrade
INSTALL_TARGETS += freebsd-base
