XRAY_SOURCE ?= https://github.com/XTLS/Xray-core.git
XRAY_COMMIT := 676eaf66f8f05d4d558ee7a74b4736623d3feeb9
XRAY_PATCH := $(CURDIR)/patches/0001-external-tun-netns.patch
XRAY_REPO := $(CURDIR)/repos/Xray-core

.PHONY: build build-xray install uninstall healthcheck probe

build: build/tun-fd build-xray

build-xray:
	mkdir -p build repos
	@set -eu; \
		if [ ! -e "$(XRAY_REPO)" ]; then \
			git clone --no-checkout "$(XRAY_SOURCE)" "$(XRAY_REPO)"; \
			git -C "$(XRAY_REPO)" checkout --detach "$(XRAY_COMMIT)"; \
		fi; \
		if [ "$$(git -C "$(XRAY_REPO)" rev-parse HEAD)" != "$(XRAY_COMMIT)" ]; then \
			printf 'Unexpected Xray commit in %s\n' "$(XRAY_REPO)" >&2; exit 1; \
		fi; \
		if ! git -C "$(XRAY_REPO)" diff --cached --quiet; then \
			printf 'Staged changes in %s\n' "$(XRAY_REPO)" >&2; exit 1; \
		fi; \
		if git -C "$(XRAY_REPO)" diff --quiet; then \
			git -C "$(XRAY_REPO)" apply "$(XRAY_PATCH)"; \
		elif ! git -C "$(XRAY_REPO)" diff --binary | cmp -s - "$(XRAY_PATCH)"; then \
			printf 'Unexpected changes in %s\n' "$(XRAY_REPO)" >&2; exit 1; \
		fi; \
		cd "$(XRAY_REPO)"; \
		CGO_ENABLED=0 go build -trimpath -o "$(CURDIR)/build/xray.tmp" ./main; \
		mv "$(CURDIR)/build/xray.tmp" "$(CURDIR)/build/xray"

build/tun-fd: src/tun-fd.c
	mkdir -p build
	$(CC) $(CPPFLAGS) $(CFLAGS) -Wall -Wextra -o $@ $< $(LDFLAGS)

install: build
	installer-framework install

uninstall:
	installer-framework uninstall

healthcheck:
	VPN_BACKEND=xray VPN_INTERFACE=xray0 python3 ../tests/healthchecks.py -v

probe:
	sudo /opt/vpn-ns/xray/launcher.sh /usr/bin/env VPN_INTERFACE=xray0 "$$(command -v python3)" ../tests/probe.py -v
