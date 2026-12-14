# Verified install, see https://github.com/FiloSottile/age/blob/main/SIGSUM.md
# The trusted release keys in share/app-age/age-sigsum-key.pub are from that page.

# renovate: datasource=github-releases depName=FiloSottile/age versioning=semver registryUrl=https://github.com
AGE_VERSION := v1.4.0
# Version recommended by SIGSUM.md; go checks it against the Go checksum database
SIGSUM_VERSION := v0.13.1

age_platform := $(shell echo ${OS} | tr A-Z a-z)
age_architecture := $(patsubst armv%,arm,$(patsubst aarch64,arm64,$(patsubst x86_64,amd64,$(ARCHITECTURE))))
age_archive := age-${AGE_VERSION}-${age_platform}-${age_architecture}.tar.gz
age_download_url := https://github.com/FiloSottile/age/releases/download/${AGE_VERSION}/${age_archive}
age_sigsum_key := share/app-age/age-sigsum-key.pub
age_path := ${PREFIX}/age

# Depends on this file, so that a version bump reinstalls. age is installed last,
# so that the target is only updated if everything before it succeeded.
$(age_path) : make/apps/age.mk ${age_sigsum_key}
	@tmp=$$(mktemp -d) && \
		curl -fsSL -o "$$tmp/age.tar.gz" "${age_download_url}" && \
		curl -fsSL -o "$$tmp/age.tar.gz.proof" "${age_download_url}.proof" && \
		GOBIN="$$tmp" go install sigsum.org/sigsum-go/cmd/sigsum-verify@${SIGSUM_VERSION} && \
		"$$tmp/sigsum-verify" -k ${age_sigsum_key} -P sigsum-generic-2025-1 \
			"$$tmp/age.tar.gz.proof" < "$$tmp/age.tar.gz" && \
		tar -xzf "$$tmp/age.tar.gz" -C "$$tmp" && \
		mkdir -p "${PREFIX}" && \
		install -m 0700 "$$tmp/age/age-keygen" "$$tmp/age/age-plugin-pq" "${PREFIX}/" && \
		install -m 0700 "$$tmp/age/age" "$@"

# Remove age installed earlier by a package manager. Not in PACKAGES_REMOVE, because
# that would also remove it where app-age is not used. brew, dpkg and rpm refuse to
# remove a package that others depend on.
ifeq (${OS},Darwin)
age_pkg_installed := ${BREW} list --formula age
age_pkg_remove := ${BREW} uninstall --formula age
else ifeq (${OS},FreeBSD)
age_pkg_installed := pkg info -e age
age_pkg_remove := pkg delete -y age
else ifneq ($(filter debian ubuntu raspbian,${DISTRIBUTION}),)
age_pkg_installed := dpkg -s age
age_pkg_remove := sudo dpkg -r age
else
age_pkg_installed := rpm -q age
age_pkg_remove := sudo rpm -e age
endif

.PHONY : age-remove-others
age-remove-others : ${age_path}
	-@if ${age_pkg_installed} >/dev/null 2>&1 ; then ${age_pkg_remove} ; fi
	@type -ap age | grep -vxF "${age_path}" | sed 's/^/WARNING: another age is still installed: /' || true

.PHONY : app-age
app-age : ${age_path} age-remove-others

.PHONY : app-age-uninstall
app-age-uninstall :
	rm ${age_path} ${PREFIX}/age-keygen ${PREFIX}/age-plugin-pq

# Encrypt and decrypt with a post-quantum key
.PHONY : test-app-age
test-app-age :
	[[ "$$(${age_path} --version)" == "${AGE_VERSION}" ]]
	[[ -x ${PREFIX}/age-plugin-pq ]]
	@set -euo pipefail ; tmp=$$(mktemp -d) ; \
		${PREFIX}/age-keygen -pq -o "$$tmp/key" ; \
		grep -q '^AGE-SECRET-KEY-PQ-' "$$tmp/key" ; \
		recipient=$$(${PREFIX}/age-keygen -y "$$tmp/key") ; \
		[[ "$$(echo secret | ${age_path} -r "$$recipient" | ${age_path} -d -i "$$tmp/key")" == secret ]]
	@echo "Testing successful."
