import json
import os
import subprocess
import time
import unittest
from ipaddress import IPv4Address, IPv4Interface
from pathlib import Path

import probe


BACKEND = os.environ.get('VPN_BACKEND', 'awg')
NAMESPACE = f'vpn-ns-{BACKEND}'
MODULE = Path('/sys/module/amneziawg')
INSTALL_DIR = Path('/opt/vpn-ns') / BACKEND
BIN_DIR = Path('/usr/bin')
LAUNCHER = str(INSTALL_DIR / 'launcher.sh')
PROFILE = INSTALL_DIR / 'client.conf'
WG = str(INSTALL_DIR / 'wg')
IPV4_DEFAULT = '0.0.0.0/0'
MAX_HANDSHAKE_AGE = 180
PROFILE_ADDRESS_QUERY = r'''
    { sub(/#.*/, ""); line = tolower($0); gsub(/[[:space:]]/, "", line) }
    line ~ /^\[/ { is_interface = (line == "[interface]") }
    is_interface && line ~ /^address=/ { print substr(line, length("address=") + 1) }
'''


class VpnHealthChecks(probe.VpnProbe):
    def _run_as_root(
        self, *command: str, expected_status: int = 0
    ) -> subprocess.CompletedProcess[str]:
        argv = ('sudo', '-n', '--', *command) if os.geteuid() else command
        return self._run(*argv, expected_status=expected_status)

    def _ip(self, *args: str, expected_status: int = 0) -> subprocess.CompletedProcess[str]:
        return self._run_as_root('ip', '-n', NAMESPACE, *args, expected_status=expected_status)

    def _in_namespace_as_root(self, *command: str) -> str:
        return self._run_as_root('ip', 'netns', 'exec', NAMESPACE, *command).stdout

    def _run_probe(self, program: str, *args: str) -> str:
        executable = str(BIN_DIR / program)
        if os.geteuid() == 0:
            return self._in_namespace_as_root(executable, *args)
        return self._run_as_root(LAUNCHER, executable, *args).stdout

    def _assert_public_ipv4(self, address: IPv4Address) -> None:
        if probe.EXPECTED_IPV4_ENV in os.environ:
            super()._assert_public_ipv4(address)
        else:
            host_ipv4 = IPv4Address(self._run(*probe.PUBLIC_IPV4_QUERY).stdout.strip())
            self.assertNotEqual(address, host_ipv4, 'The namespace and host share a public IPv4')


class AwgHealthChecks(VpnHealthChecks):
    def _default_ipv4_peer(self) -> str:
        output = self._in_namespace_as_root(WG, 'show', probe.INTERFACE, 'allowed-ips')
        peers = [row[0] for row in map(str.split, output.splitlines()) if IPV4_DEFAULT in row[1:]]
        self.assertEqual(len(peers), 1, f'Expected one peer with {IPV4_DEFAULT} in AllowedIPs')
        return peers[0]

    def _ping(self, count: int) -> None:
        self._in_namespace_as_root(
            'ping', '-4', '-n', '-c', str(count), '-W', '2', '-w', '8', probe.IPV4_PROBE
        )

    def test_kernel_module_is_loaded(self) -> None:
        self.assertTrue(MODULE.is_dir(), 'The amneziawg kernel module is not loaded')

    def test_tunnel_ipv4_address_matches_profile(self) -> None:
        values = self._run_as_root('awk', PROFILE_ADDRESS_QUERY, str(PROFILE)).stdout
        addresses = [
            address
            for line in values.splitlines()
            for address in line.split(',')
            if address and ':' not in address
        ]
        self.assertEqual(len(addresses), 1, f'Expected one IPv4 address with a prefix in {PROFILE}')
        self.assertIn('/', addresses[0], f'The IPv4 address in {PROFILE} has no prefix')
        expected = IPv4Interface(addresses[0])
        links = json.loads(self._ip('-j', '-4', 'addr', 'show', 'dev', probe.INTERFACE).stdout)
        assigned = {
            IPv4Interface(f'{info["local"]}/{info["prefixlen"]}')
            for link in links
            for info in link['addr_info']
        }
        self.assertIn(expected, assigned, f'Unexpected IPv4 addresses on {probe.INTERFACE}: {assigned}')

    def test_ipv4_route_uses_tunnel(self) -> None:
        self._default_ipv4_peer()
        super().test_ipv4_route_uses_tunnel()

    def test_ipv4_connectivity(self) -> None:
        self._ping(count=3)

    def test_handshake_is_recent(self) -> None:
        peer = self._default_ipv4_peer()
        self._ping(count=1)
        output = self._in_namespace_as_root(WG, 'show', probe.INTERFACE, 'latest-handshakes')
        handshakes = dict(map(str.split, output.splitlines()))
        timestamp = int(handshakes.get(peer, '0'))
        self.assertGreater(timestamp, 0, 'No handshake with the default IPv4 peer')
        age = int(time.time()) - timestamp
        self.assertIn(age, range(MAX_HANDSHAKE_AGE + 1), f'Handshake age is {age} seconds')

    @unittest.skipUnless(os.environ.get(probe.EXPECTED_IPV4_ENV), 'Set VPN_EXPECTED_IPV4 to check the AWG egress IP')
    def test_public_ipv4(self) -> None:
        super().test_public_ipv4()



class XrayHealthChecks(VpnHealthChecks):
    @unittest.skipUnless(os.environ.get(probe.EXPECTED_IPV4_ENV), 'Set VPN_EXPECTED_IPV4 to check the Xray egress IP')
    def test_public_ipv4(self) -> None:
        super().test_public_ipv4()

    def test_xray_service_is_active(self) -> None:
        self._run('systemctl', 'is-active', '--quiet', f'{NAMESPACE}.service')


def load_tests(
    loader: unittest.TestLoader, _tests: unittest.TestSuite, _pattern: str | None,
) -> unittest.TestSuite:
    checks = {'awg': AwgHealthChecks, 'xray': XrayHealthChecks}
    if BACKEND not in checks:
        raise ValueError(f'Unsupported VPN_BACKEND: {BACKEND!r}')
    return loader.loadTestsFromTestCase(checks[BACKEND])


if __name__ == '__main__':
    if os.geteuid() != 0:
        auth = subprocess.run(('sudo', '-v'))
        if auth.returncode != 0:
            raise SystemExit(auth.returncode)
    unittest.main()
