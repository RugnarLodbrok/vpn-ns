# Add a KDE shortcut for `vpn-ns`

1. Create a file with a unique name in `~/.local/share/applications/`
   - use format <app_name>_vpn.desktop
2. Add the desktop entry below. Change `Name` and `Icon` for your application.

   ```ini
   [Desktop Entry]
   Type=Application
   Name=Konsole via VPN
   Exec=/usr/bin/sudo -n /opt/vpn-ns/awg/launcher.sh /usr/bin/konsole --separate
   Icon=utilities-terminal
   Terminal=false
   DBusActivatable=false
   Categories=System;TerminalEmulator;
   ```

3. Keep `DBusActivatable=false` so KDE uses `Exec`.

See [launcher.md](launcher.md) for launcher arguments and environment variables.
