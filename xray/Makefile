.PHONY: build install uninstall probe

build: tun-fd

tun-fd: src/tun-fd.c
	$(CC) $(CPPFLAGS) $(CFLAGS) -Wall -Wextra -o $@ $< $(LDFLAGS)

install:
	installer-framework install

uninstall:
	installer-framework uninstall

probe:
	VPN_INTERFACE=xray0 python3 ../tests/probe.py -v
