# Run an Application in `vpn-ns` Without a Password Prompt

## Goal

To run an app in a non-default network namespace, without entering password


## with `sudoers`

1. Add a `NOPASSWD` rule in `/etc/sudoers.d/` for the user and the exact launch command.
2. Set `Exec=` in the `.desktop` file to run the command with `sudo -n`.
3. Use `ip netns exec` to enter `vpn-ns`. Start the application with the user's permissions.

## with polkit

1. Define a polkit action for a helper that enters `vpn-ns` and starts the application with the user's permissions.
2. Add a rule in `/etc/polkit-1/rules.d/` to authorize that action for the user without a password prompt.
3. Set `Exec=` in the `.desktop` file to run the helper with `pkexec`.
