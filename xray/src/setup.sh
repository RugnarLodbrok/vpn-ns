#!/bin/bash
set -euo pipefail

export PATH=/usr/sbin:/usr/bin
readonly namespace='${namespace}'
readonly interface='${tun_interface}'
readonly address='${tun_address}'
readonly mtu='${tun_mtu}'
readonly install_dir='${install_dir}'

remove_namespace() {
    if ip -n "$namespace" link show dev "$interface" >/dev/null 2>&1; then
        ip -n "$namespace" tuntap del dev "$interface" mode tun
    fi
    ip netns delete "$namespace"
}

start_namespace() {
    ip netns add "$namespace"
    trap 'remove_namespace' EXIT
    ip -n "$namespace" link set lo up
    ip -n "$namespace" tuntap add dev "$interface" mode tun
    ip -n "$namespace" link set dev "$interface" mtu "$mtu" up
    ip -4 -n "$namespace" addr add "$address" dev "$interface"
    ip -4 -n "$namespace" route add default dev "$interface"
    trap - EXIT
}

start_xray() {
    local config
    config=$(jq -es --arg interface "$interface" --argjson mtu "$mtu" \
        -f "$install_dir/client-config.jq" "$install_dir/client.json")
    exec "$install_dir/tun-fd" "/run/netns/$namespace" "$interface" "$install_dir/xray" <<< "$config"
}

case "${1:-}" in
    start) start_namespace ;;
    stop) remove_namespace ;;
    run) start_xray ;;
    *) printf 'Usage: %s {start|stop|run}\n' "${0##*/}" >&2; exit 2 ;;
esac
