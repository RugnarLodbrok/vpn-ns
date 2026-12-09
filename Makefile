.PHONY: install uninstall healthcheck probe

install:
	installer-framework install

uninstall:
	installer-framework uninstall

healthcheck:
	python3 tests/healthchecks.py -v

probe:
	python3 tests/probe.py -v
