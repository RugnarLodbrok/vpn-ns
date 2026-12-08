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
