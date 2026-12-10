#!/bin/bash
set -euo pipefail

export PATH=/usr/sbin:/usr/bin
readonly namespace='${namespace}'
readonly interface='${tun_interface}'
readonly address='${tun_address}'
readonly mtu='${tun_mtu}'
readonly install_dir='${install_dir}'
readonly profile="$install_dir/client.json"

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

subscription_url() {
    local env_file=$1 entry url
    if [[ ! -f $env_file || ! -r $env_file ]]; then
        printf 'Create %s from .env.example and set XRAY_SUBSCRIPTION_URL.\n' "$env_file" >&2
        return 1
    fi
    if ! entry=$(grep '^XRAY_SUBSCRIPTION_URL=' -- "$env_file"); then
        printf 'Set XRAY_SUBSCRIPTION_URL in %s.\n' "$env_file" >&2
        return 1
    fi
    url=${entry#*=}
    url=${url%$'\r'}
    if [[ $url == \"*\" || $url == \'*\' ]]; then
        url=${url:1:-1}
    fi
    if [[ ! $url =~ ^https?://[^[:space:]\"\\]+$ ]]; then
        printf 'Expected one HTTP or HTTPS subscription URL in %s.\n' "$env_file" >&2
        return 1
    fi
    printf '%s\n' "$url"
}

render_config() {
    jq -es --arg interface "$interface" --argjson mtu "$mtu" \
        -f "$install_dir/client-config.jq" "$1"
}

refresh_subscription() (
    local url download
    url=$(subscription_url "$install_dir/.env")
    download=$(mktemp -- "$install_dir/.client.json.XXXXXXXX")
    trap 'rm -f -- "$download"' EXIT

    # Read the URL from stdin to keep the subscription credential out of curl's arguments.
    printf 'url = "%s"\n' "$url" | curl --disable --config - --globoff --fail --silent --show-error \
        --location --proto '=http,https' --proto-redir '=http,https' \
        --connect-timeout 10 --max-time 30 --output "$download"
    render_config "$download" | "$install_dir/xray" run -test -c stdin:
    mv -fT -- "$download" "$profile"
)

start_xray() {
    local config
    config=$(render_config "$profile")
    exec "$install_dir/tun-fd" "/run/netns/$namespace" "$interface" "$install_dir/xray" <<< "$config"
}

case "${1:-}" in
    start) start_namespace ;;
    stop) remove_namespace ;;
    check-env) subscription_url "$2" >/dev/null ;;
    refresh) refresh_subscription ;;
    run) start_xray ;;
    *) printf 'Usage: %s {start|stop|check-env FILE|refresh|run}\n' "${0##*/}" >&2; exit 2 ;;
esac
