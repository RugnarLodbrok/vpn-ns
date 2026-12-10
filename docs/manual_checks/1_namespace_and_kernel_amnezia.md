# Network Namespace and AmneziaWG Kernel Module

## Target state

The host runs the `amneziawg` kernel module. The `vpn-ns` network namespace contains only `lo` and `awg0`. The `lo` interface is up. The `awg0` interface is down.

Host: Bazzite with kernel `7.3.6-ogc3.1.fc45.x86_64`.

## Manual setup

### Create the Network Namespace

List the named network namespaces. The list was empty.

```bash
ip netns list
```

Create `vpn-ns`. Set the loopback interface `lo` up.

```bash
sudo ip netns add vpn-ns &&
sudo ip -n vpn-ns link set lo up &&
sudo ip -n vpn-ns -br link show
```

The output showed only `lo`, with the `UP` flag.

### Build the Kernel Module

`modprobe` could not find `amneziawg`. The host had `kernel-devel` for the running kernel.

```bash
sudo modprobe amneziawg
rpm -q kernel-devel
```

From the project directory, get the AmneziaWG source code and build the module.

```bash
git clone --depth 1 https://github.com/amnezia-vpn/amneziawg-linux-kernel-module.git &&
make -C amneziawg-linux-kernel-module/src
```

Compare the kernel release in `vermagic` with the output of `uname -r`. The releases matched.

```bash
modinfo ./amneziawg-linux-kernel-module/src/amneziawg.ko
uname -r
```

### Load the Kernel Module

Load the dependencies shown by `modinfo`. Load the module from the project directory.

```bash
sudo modprobe -a udp_tunnel ip6_udp_tunnel libcurve25519 &&
sudo insmod ./amneziawg-linux-kernel-module/src/amneziawg.ko &&
lsmod | rg '^amneziawg\s'
```

The output showed `amneziawg`. The module stays loaded until unload or reboot.

### Move the VPN Interface

On the host, create `awg0` if it does not exist. Use the `amneziawg` interface type.

```bash
sudo ip link add dev awg0 type amneziawg
```

Move `awg0` to `vpn-ns`. List the interfaces in `vpn-ns`.

```bash
sudo ip link set dev awg0 netns vpn-ns &&
sudo ip -n vpn-ns -br link show
```

The output showed only `lo` and `awg0`. `lo` was up. `awg0` was down.
