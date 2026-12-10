# Run applications with the launcher

The examples use the AWG launcher. For Xray, use `/opt/vpn-ns/xray/launcher.sh`.
The launcher requires an absolute path as its first argument.

## Absolute path

```bash
sudo /opt/vpn-ns/awg/launcher.sh /usr/bin/curl -4fsS --noproxy '*' --max-time 10 https://api.ipify.org
```

## Environment variable

Use `/usr/bin/env` to set a variable for the application.

```bash
sudo /opt/vpn-ns/awg/launcher.sh /usr/bin/env VPN_INTERFACE=awg0 /usr/bin/python3 ../tests/probe.py -v
```

Quote the full assignment if the value contains spaces.

```bash
sudo /opt/vpn-ns/awg/launcher.sh /usr/bin/env "MY_VAR=hello world" /usr/bin/konsole --separate
```

## Resolve an application from PATH

The shell resolves `python3` from the user's `PATH` before `sudo` starts.
This example assumes `command -v` returns an absolute path.

```bash
sudo /opt/vpn-ns/awg/launcher.sh /usr/bin/env VPN_INTERFACE=awg0 "$(command -v python3)" ../tests/probe.py -v
```

## Relative executable path

Use `realpath` to convert a relative executable path before `sudo` starts.

```bash
sudo /opt/vpn-ns/awg/launcher.sh "$(realpath ./my-app)" --help
```
