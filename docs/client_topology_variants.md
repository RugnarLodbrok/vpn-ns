# VPN client topology variants

Applications run in a separate network namespace. The namespace routes their traffic through a VPN interface. Applications must lose internet access if the VPN connection fails.

The variants differ in how VPN traffic reaches the host namespace and the remote server.

## 1. Xray in the application namespace with `veth`

```text
[Application namespace: apps -> TUN -> Xray] -- veth --> [Host namespace] --> VPN server
```

Xray opens `TUN` in the same namespace as the applications. A `veth` pair gives Xray a route through the host to the VPN server.

Xray manages `TUN` directly. The host must forward the VPN connection, and packet filtering must restrict `veth` access to Xray's connection to the VPN server.

## 2. Xray in the host namespace with a `TUN` file descriptor

```text
[Application namespace: apps -> TUN] -- open TUN FD --> [Host namespace: Xray] --> VPN server
```

Xray reads the original IP packets through an open `TUN` file descriptor. Xray sends the traffic over an encrypted connection that it opens in the host namespace.

The application namespace needs only loopback and `TUN`. Open `TUN` in that namespace and pass its file descriptor to Xray at startup. [Xray TUN documentation](https://xtls.github.io/en/config/inbounds/tun.html)

## 3. WireGuard with a local transport on the host

```text
[Application namespace: apps -> WireGuard interface]
    -- encrypted WireGuard packets --> [Host namespace: UDP socket -> loopback -> wstunnel]
    --> remote server
```

Create the `WireGuard` interface in the host namespace and move it into the application namespace. The kernel keeps the `WireGuard` UDP socket in the host namespace and encrypts the packets before sending them. [WireGuard namespace documentation](https://www.wireguard.com/netns/)

In Fafnir, the peer endpoint is on the host's loopback interface. `wstunnel` receives the encrypted UDP packets there and carries them to the remote server over WebSocket Secure (`WSS`). The application namespace needs only loopback and the `WireGuard` interface.
