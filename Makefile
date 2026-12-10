.PHONY: install uninstall healthcheck probe

install:
	installer-framework install

uninstall:
	installer-framework uninstall

healthcheck:
	VPN_BACKEND=awg VPN_INTERFACE=awg0 python3 tests/healthchecks.py -v

probe:
	VPN_INTERFACE=awg0 python3 tests/probe.py -v
