# AmneziaWG Tunnel in the VPN Network Namespace

Configure and test the AmneziaWG tunnel in `vpn-ns` with the existing test server.

## Target state

Applications in `vpn-ns` use `awg0` for external traffic and DNS. If the tunnel fails, external access from `vpn-ns` stops. The host keeps its network access.

## Prerequisites

- Complete the [network namespace and kernel module setup](1_namespace_and_kernel_amnezia.md).
- Use the existing AmneziaVPN connection for the initial test. Set up a dedicated server after the tests.

## Manual setup

A working AmneziaVPN connection is available for the test server.

### Build AmneziaWG Tools

From the project directory, get the source code. Build the `wg` executable. Check its version.

```bash
git clone --depth 1 https://github.com/amnezia-vpn/amneziawg-tools.git &&
make -C amneziawg-tools/src &&
./amneziawg-tools/src/wg --version
```

The executable reported version `v3.1.20260812`.

### Apply the Client Profile

Set `awg_profile` to the path of the client profile. Run these commands from the project directory.

```bash
awg_profile="$HOME/Downloads/amnezia_for_awg.conf"
(
  set -o pipefail
  sed -E '/^[[:space:]]*(Address|DNS)[[:space:]]*=/Id' "$awg_profile" |
    sudo ip netns exec vpn-ns env WG_ENDPOINT_RESOLUTION_RETRIES=0 \
      "$PWD/amneziawg-tools/src/wg" setconf awg0 /dev/stdin
)
```

The command applied the tunnel parameters to `awg0`. Configure the address and DNS in later steps.

### Set the IPv4 Address

Replace the example address with the IPv4 address and prefix from `Address` in the client profile.

```bash
awg_ipv4='10.8.1.2/32'
sudo ip -4 -n vpn-ns addr add "$awg_ipv4" dev awg0 &&
sudo ip -n vpn-ns link set dev awg0 up &&
sudo ip -4 -n vpn-ns -br addr show dev awg0
```

The output showed the configured IPv4 address on `awg0`.

### Add the IPv4 Default Route

Check that `AllowedIPs` includes `0.0.0.0/0`. If it does, add the default route in `vpn-ns`.

```bash
sudo ip netns exec vpn-ns "$PWD/amneziawg-tools/src/wg" show awg0 allowed-ips |
  rg -o '\b0\.0\.0\.0/0\b' &&
sudo ip -4 -n vpn-ns route add default dev awg0 &&
sudo ip -4 -n vpn-ns route get 1.1.1.1
```

The route lookup selected `awg0` for `1.1.1.1`.

### Test IPv4 and the Handshake

Send three IPv4 echo requests from `vpn-ns`. Show the latest handshake time.

```bash
sudo ip netns exec vpn-ns ping -4 -n -c 3 -W 2 1.1.1.1
sudo ip netns exec vpn-ns "$PWD/amneziawg-tools/src/wg" show awg0 latest-handshakes |
  awk '{ print $2 }'
```

All three requests received replies. The handshake time was greater than zero.

### Configure DNS in the Network Namespace

Create the configuration directory for `vpn-ns`. Set the DNS servers from `DNS` in the client profile.

```bash
sudo mkdir -p /etc/netns/vpn-ns &&
printf 'nameserver %s\n' 1.1.1.1 1.0.0.1 |
  sudo tee /etc/netns/vpn-ns/resolv.conf >/dev/null
```

For `vpn-ns`, set the `hosts` lookup order to `files dns`.

```bash
sed -E 's/^hosts:.*/hosts: files dns/' /etc/nsswitch.conf |
  sudo tee /etc/netns/vpn-ns/nsswitch.conf >/dev/null
```

Test a DNS query and a system name lookup.

```bash
sudo ip netns exec vpn-ns dig -4 example.com A +time=3 +tries=1 +noall +answer +stats
sudo ip netns exec vpn-ns getent ahostsv4 example.com
```

`dig` received an answer from `1.1.1.1`. `getent` returned IPv4 addresses for `example.com`.

### Check IPv6 Configuration

Check `Address` and `AllowedIPs` in the client profile. List the IPv6 routes in `vpn-ns`.

```bash
rg -i '^[[:space:]]*(Address|AllowedIPs)[[:space:]]*=' "$awg_profile"
sudo ip -6 -n vpn-ns route show
```

The profile set an IPv4 address and included `::/0` in `AllowedIPs`. The IPv6 route table was empty.

### Compare the Public IPv4 Addresses

Query the public IPv4 address from `vpn-ns`. Repeat the query from the host.

```bash
sudo ip netns exec vpn-ns curl -4fsS --noproxy '*' --max-time 10 -w '\n' https://api.ipify.org
curl -4fsS --noproxy '*' --max-time 10 -w '\n' https://api.ipify.org
```

The two queries returned different public IPv4 addresses.

### Test with the Interface Down

Replace the example address with the LAN router address. Set `awg0` down, then test access from `vpn-ns` and from the host.

```bash
lan_router='192.168.1.1'
(
  sudo ip -n vpn-ns link set dev awg0 down || exit
  trap 'sudo ip -n vpn-ns link set dev awg0 up &&
        sudo ip -4 -n vpn-ns route replace default dev awg0' EXIT

  sudo ip netns exec vpn-ns ping -4 -n -c 1 -W 2 1.1.1.1
  sudo ip netns exec vpn-ns ping -4 -n -c 1 -W 2 "$lan_router"
  sudo ip netns exec vpn-ns dig -4 @1.1.1.1 example.com A +time=2 +tries=1
  sudo ip netns exec vpn-ns timeout 5s getent ahostsv4 example.com
  curl -4fsS --noproxy '*' --max-time 10 -w '\n' https://api.ipify.org
)
```

The network was unreachable for both pings and for `dig`. `getent` returned no addresses. The host still had IPv4 access.

### Test with the VPN Server Unreachable

Keep `awg0` up. Drop outgoing UDP packets from the tunnel port on the host. Repeat the access tests.

```bash
lan_router='192.168.1.1'
(
  awg_port=$(sudo ip netns exec vpn-ns "$PWD/amneziawg-tools/src/wg" show awg0 listen-port) || exit
  [[ "$awg_port" =~ ^[1-9][0-9]*$ ]] || exit 1

  test_table="vpn_ns_test_$$"
  sudo nft create table inet "$test_table" || exit
  trap 'sudo nft delete table inet "$test_table"' EXIT
  sudo nft add chain inet "$test_table" output \
    '{ type filter hook output priority -150; policy accept; }' || exit
  sudo nft add rule inet "$test_table" output udp sport "$awg_port" counter drop || exit

  sudo ip -n vpn-ns -br link show dev awg0
  sudo ip netns exec vpn-ns ping -4 -n -c 1 -W 2 1.1.1.1
  sudo ip netns exec vpn-ns ping -4 -n -c 1 -W 2 "$lan_router"
  sudo ip netns exec vpn-ns dig -4 @1.1.1.1 example.com A +time=2 +tries=1
  sudo ip netns exec vpn-ns timeout 5s getent ahostsv4 example.com
  curl -4fsS --noproxy '*' --max-time 10 -w '\n' https://api.ipify.org
  sudo nft list chain inet "$test_table" output
)
```

`awg0` stayed up. Both pings and the DNS queries received no answers. The host still had IPv4 access. The rule dropped four packets.

### Verify Recovery

Look for the temporary firewall table. Check the route to an external IPv6 address. Query the public IPv4 address again.

```bash
sudo nft list tables | rg '^table inet vpn_ns_test_'
sudo ip -6 -n vpn-ns route get 2606:4700:4700::1111
sudo ip netns exec vpn-ns curl -4fsS --noproxy '*' --max-time 10 -w '\n' https://api.ipify.org
```

The table list showed no test table. The IPv6 route lookup returned `Network is unreachable`. The public IPv4 address matched the VPN address from the earlier test.
