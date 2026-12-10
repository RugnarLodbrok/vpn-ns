import json
import os
import subprocess
import unittest
from ipaddress import IPv4Address


INTERFACE = os.environ.get('VPN_INTERFACE', 'awg0')
LOOPBACK = 'lo'
IPV4_PROBE = '1.1.1.1'
IPV6_PROBE = '2606:4700:4700::1111'
DNS_NAME = 'example.com'
PUBLIC_IPV4_QUERY = ('curl', '-4fsS', '--noproxy', '*', '--max-time', '10', 'https://api.ipify.org')
EXPECTED_IPV4_ENV = 'VPN_EXPECTED_IPV4'
COMMAND_TIMEOUT = 15
ROUTE_LOOKUP_FAILURE = 2


class VpnProbe(unittest.TestCase):
    def _run(self, *command: str, expected_status: int = 0) -> subprocess.CompletedProcess[str]:
        try:
            result = subprocess.run(
                command,
                capture_output=True,
                text=True,
                timeout=COMMAND_TIMEOUT,
                env={**os.environ, 'LC_ALL': 'C'},
            )
        except (OSError, subprocess.TimeoutExpired) as error:
            self.fail(f'Could not run {command!r}: {error}')
        self.assertEqual(
            result.returncode, expected_status,
            f'{command!r} exited with status {result.returncode}: {result.stderr.strip()}',
        )
        return result

    def _ip(self, *args: str, expected_status: int = 0) -> subprocess.CompletedProcess[str]:
        return self._run('ip', *args, expected_status=expected_status)

    def _run_probe(self, program: str, *args: str) -> str:
        return self._run(program, *args).stdout

    def _assert_public_ipv4(self, address: IPv4Address) -> None:
        expected_ipv4 = os.environ.get(EXPECTED_IPV4_ENV)
        if expected_ipv4 is not None:
            self.assertEqual(address, IPv4Address(expected_ipv4))

    def test_namespace_interfaces_are_up(self) -> None:
        links = json.loads(self._ip('-j', 'link', 'show').stdout)
        flags = {link['ifname']: link['flags'] for link in links}
        for interface in (LOOPBACK, INTERFACE):
            with self.subTest(interface=interface):
                self.assertIn(interface, flags, f'{interface} is missing from the VPN namespace')
                self.assertIn('UP', flags[interface], f'{interface} is down in the VPN namespace')

    def test_ipv4_route_uses_tunnel(self) -> None:
        routes = json.loads(self._ip('-j', '-4', 'route', 'get', IPV4_PROBE).stdout)
        self.assertTrue(routes, f'No IPv4 route to {IPV4_PROBE}')
        self.assertEqual(routes[0].get('dev'), INTERFACE, f'Unexpected route to {IPV4_PROBE}: {routes}')

    def test_dns_query(self) -> None:
        output = self._run_probe(
            'dig', '-r', '-4', DNS_NAME, 'A', '+time=3', '+tries=1', '+noall', '+answer'
        )
        records = [row for row in map(str.split, output.splitlines()) if len(row) == 5]
        self.assertTrue(any(row[3] == 'A' for row in records), f'No DNS A record for {DNS_NAME}')

    def test_system_lookup(self) -> None:
        output = self._run_probe('getent', 'ahostsv4', DNS_NAME)
        self.assertTrue(output.strip(), f'System lookup returned no IPv4 addresses for {DNS_NAME}')

    def test_public_ipv4(self) -> None:
        address = IPv4Address(self._run_probe(*PUBLIC_IPV4_QUERY).strip())
        self._assert_public_ipv4(address)

    def test_no_external_ipv6_route(self) -> None:
        result = self._ip('-6', 'route', 'get', IPV6_PROBE, expected_status=ROUTE_LOOKUP_FAILURE)
        self.assertIn('Network is unreachable', result.stderr)


if __name__ == '__main__':
    unittest.main()
