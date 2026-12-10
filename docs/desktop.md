# Add a KDE shortcut for `vpn-ns`

1. Create a file with a unique name in `~/.local/share/applications/`
   - use format <app_name>_vpn.desktop
2. Add the desktop entry below. Change `Name` and `Icon` for your application.

   ```ini
   [Desktop Entry]
   Type=Application
   Name=Konsole via VPN
   Exec=/usr/bin/sudo -n /opt/vpn-ns/launcher.sh /usr/bin/konsole --separate
   Icon=utilities-terminal
   Terminal=false
   DBusActivatable=false
   Categories=System;TerminalEmulator;
   ```

3. In `Exec`, put the absolute path to the application after the launcher path. Put the application arguments after that path. Keep `DBusActivatable=false` so KDE uses `Exec`.

## Set an environment variable for the application

1. In `Exec`, put `/usr/bin/env` after the launcher path.
2. Put the `NAME=value` assignment after `/usr/bin/env`, followed by the application path and its arguments.

   ```ini
   Exec=/usr/bin/sudo -n /opt/vpn-ns/launcher.sh /usr/bin/env MY_VAR=abc /usr/bin/konsole --separate
   ```

### Values with spaces

Put double quotes around the full `NAME=value` assignment.

```ini
Exec=/usr/bin/sudo -n /opt/vpn-ns/launcher.sh /usr/bin/env "MY_VAR=hello world" /usr/bin/konsole --separate
```

The launcher runs `/usr/bin/env` as your user inside `vpn-ns`. The current `sudoers` rule applies to both examples.
