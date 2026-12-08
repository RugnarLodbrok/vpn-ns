#!/bin/bash
set -euo pipefail

readonly namespace=vpn-ns
readonly interface=awg0
readonly install_dir='${install_dir}'
readonly wg="$install_dir/wg"
readonly profile="$install_dir/client.conf"
readonly module_dir="$install_dir/modules"

load_module() {
  local module_file="$module_dir/$(uname -r)/amneziawg.ko"

  if [[ -d /sys/module/amneziawg ]]; then
    return
  fi
  if [[ ! -r $module_file ]]; then
    printf 'Missing module for the running kernel: %s\n' "$module_file" >&2
    return 1
  fi
  modprobe -a udp_tunnel ip6_udp_tunnel libcurve25519
  insmod "$module_file"
}

remove_namespace() {
  if ip -n "$namespace" link show dev "$interface" >/dev/null 2>&1; then
    ip -n "$namespace" link delete dev "$interface"
  fi
  ip netns delete "$namespace"
}

read_ipv4_address() {
  awk '
    {
      sub(/#.*/, "")
      gsub(/[[:space:]]/, "")
      line = tolower($0)
    }
    line ~ /^\[/ { is_interface = (line == "[interface]") }
    is_interface && line ~ /^address=/ {
      count = split(substr(line, length("address=") + 1), addresses, ",")
      for (i = 1; i <= count; i++) {
        if (addresses[i] ~ /^[0-9]+(\.[0-9]+){3}\/[0-9]+$/) {
          ipv4 = addresses[i]
          matches++
        }
      }
    }
    END {
      if (matches != 1) exit 1
      print ipv4
    }
  ' "$1"
}

start_namespace() {
  local ipv4
  if [[ ! -f $profile || ! -r $profile ]]; then
    printf 'The original AmneziaWG profile is unavailable.\n' >&2
    return 1
  fi
  if ! ipv4=$(read_ipv4_address "$profile"); then
    printf 'Expected one IPv4 address with a prefix in [Interface] Address.\n' >&2
    return 1
  fi
  load_module

  ip netns add "$namespace"
  trap 'remove_namespace' EXIT
  ip -n "$namespace" link set lo up

  ip link add dev "$interface" type amneziawg
  if ! ip link set dev "$interface" netns "$namespace"; then
    ip link delete dev "$interface"
    return 1
  fi

  # Endpoint hostnames are not supported; use a numeric IPv4 address.
  if ! grep -viE '^[[:space:]]*(Address|DNS)[[:space:]]*=' -- "$profile" |
    ip netns exec "$namespace" "$wg" setconf "$interface" /dev/stdin 2>/dev/null; then
    printf 'Could not apply the AmneziaWG profile.\n' >&2
    return 1
  fi
  if ! ip netns exec "$namespace" "$wg" show "$interface" allowed-ips |
    awk '{ for (i = 2; i <= NF; i++) if ($i == "0.0.0.0/0") found = 1 } END { exit !found }'; then
    printf 'AmneziaWG AllowedIPs must include 0.0.0.0/0.\n' >&2
    return 1
  fi
  ip -4 -n "$namespace" addr add "$ipv4" dev "$interface"
  ip -n "$namespace" link set dev "$interface" up
  ip -4 -n "$namespace" route add default dev "$interface"
  trap - EXIT
}

case "${1:-}" in
  start) start_namespace ;;
  stop) remove_namespace ;;
  *) printf 'Usage: %s {start|stop}\n' "${0##*/}" >&2; exit 2 ;;
esac
