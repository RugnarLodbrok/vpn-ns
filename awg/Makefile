MODULE_SOURCE ?= https://github.com/amnezia-vpn/amneziawg-linux-kernel-module.git
TOOLS_SOURCE ?= https://github.com/amnezia-vpn/amneziawg-tools.git
MODULE_COMMIT := 63ed35de3d3f135b17e8eae0b84949e7700303be
TOOLS_COMMIT := ee0f0a9aa34ff0a0da4b3433b9512781cfe02843
MODULE_REPO := $(CURDIR)/repos/amneziawg-linux-kernel-module
TOOLS_REPO := $(CURDIR)/repos/amneziawg-tools

.PHONY: build build-module build-tools install uninstall healthcheck probe

build: build-module build-tools

build-module:
	@mkdir -p repos build
	@if [ ! -e "$(MODULE_REPO)" ]; then \
		git clone --no-checkout "$(MODULE_SOURCE)" "$(MODULE_REPO)"; \
		git -C "$(MODULE_REPO)" checkout --detach "$(MODULE_COMMIT)"; \
	fi
	@test "$$(git -C "$(MODULE_REPO)" rev-parse HEAD)" = "$(MODULE_COMMIT)" || \
		{ echo 'Unexpected AmneziaWG kernel module commit' >&2; exit 1; }
	@git -C "$(MODULE_REPO)" diff --quiet && git -C "$(MODULE_REPO)" diff --cached --quiet || \
		{ echo 'AmneziaWG kernel module has tracked changes' >&2; exit 1; }
	$(MAKE) -C "$(MODULE_REPO)/src"
	cp "$(MODULE_REPO)/src/amneziawg.ko" build/amneziawg.ko

build-tools:
	@mkdir -p repos build
	@if [ ! -e "$(TOOLS_REPO)" ]; then \
		git clone --no-checkout "$(TOOLS_SOURCE)" "$(TOOLS_REPO)"; \
		git -C "$(TOOLS_REPO)" checkout --detach "$(TOOLS_COMMIT)"; \
	fi
	@test "$$(git -C "$(TOOLS_REPO)" rev-parse HEAD)" = "$(TOOLS_COMMIT)" || \
		{ echo 'Unexpected AmneziaWG tools commit' >&2; exit 1; }
	@git -C "$(TOOLS_REPO)" diff --quiet && git -C "$(TOOLS_REPO)" diff --cached --quiet || \
		{ echo 'AmneziaWG tools has tracked changes' >&2; exit 1; }
	$(MAKE) -C "$(TOOLS_REPO)/src"
	cp "$(TOOLS_REPO)/src/wg" build/wg

install: build
	installer-framework install

uninstall:
	installer-framework uninstall

healthcheck:
	VPN_BACKEND=awg VPN_INTERFACE=awg0 python3 ../tests/healthchecks.py -v

probe:
	sudo /opt/vpn-ns/awg/launcher.sh /usr/bin/env VPN_INTERFACE=awg0 "$$(command -v python3)" ../tests/probe.py -v
