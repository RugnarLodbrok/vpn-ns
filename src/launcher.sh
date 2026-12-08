#!/bin/bash
set -euo pipefail

export PATH=/usr/sbin:/usr/bin
readonly namespace=vpn-ns

if (( $# == 0 )) || [[ $1 != /* ]]; then
    printf 'Usage: %s /absolute/path/to/application [arguments...]\n' "${0##*/}" >&2
    exit 2
fi

if (( EUID != 0 )) || [[ ! ${SUDO_UID:-} =~ ^[1-9][0-9]*$ || ! ${SUDO_GID:-} =~ ^[0-9]+$ ]]; then
    printf '%s\n' 'Run this helper via sudo from a non-root account.' >&2
    exit 1
fi

session_env=()
for name in XDG_RUNTIME_DIR WAYLAND_DISPLAY DISPLAY XAUTHORITY DBUS_SESSION_BUS_ADDRESS XDG_CURRENT_DESKTOP; do
    if [[ -v "$name" ]]; then
        session_env+=("$name=${!name}")
    fi
done

exec ip netns exec "$namespace" \
    /usr/bin/setpriv \
    --reuid="$SUDO_UID" --regid="$SUDO_GID" --init-groups \
    --inh-caps=-all --ambient-caps=-all --reset-env \
    /usr/bin/env "${session_env[@]}" "$@"
