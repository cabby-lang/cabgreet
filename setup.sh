#!/bin/sh
# setup.sh -- what installing Cabgreet does as root:
#
#   ./setup.sh cache [DESTDIR]   /var/cache/cabgreet, greetd's user's (what's
#                                remembered: who logged in last, and with what)
#   ./setup.sh greetd            greetd told to use Cabgreet: the command of
#                                /etc/greetd/config.toml's [default_session]
#                                made `cabgreet start` (the file before kept as
#                                config.toml.before-cabgreet; put it back to undo)
set -eu

CONFIG=/etc/greetd/config.toml

# the user greetd runs its greeter as: its config's, or the usual one
greeter_user() {
	User=
	[ -f "$CONFIG" ] && User=$(sed -n '/^\[default_session\]/,/^\[/s/^[[:space:]]*user[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$CONFIG" | head -n 1)
	if [ -z "$User" ]; then
		for Try in greeter _greetd; do
			id "$Try" >/dev/null 2>&1 && { User=$Try; break; }
		done
	fi
	echo "$User"
}

case ${1:-} in
cache)
	Dest=${2:-}
	install -d "$Dest/var/cache/cabgreet"
	User=$(greeter_user)
	if [ -z "$Dest" ] && [ -n "$User" ]; then
		chown "$User" /var/cache/cabgreet
		echo "/var/cache/cabgreet: $User's (greetd's greeter)"
	else
		echo "/var/cache/cabgreet: made (chown it to greetd's greeter user, so it can remember who logged in)"
	fi
	;;
greetd)
	command -v greetd >/dev/null || [ -x /usr/bin/greetd ] || [ -x /usr/sbin/greetd ] || {
		echo "setup.sh: greetd isn't installed (pacman -S greetd, or apt install greetd)"
		exit 1
	}
	if [ ! -f "$CONFIG" ]; then
		install -d /etc/greetd
		printf '[terminal]\nvt = 1\n\n[default_session]\ncommand = "cabgreet start"\nuser = "%s"\n' "$(greeter_user)" >"$CONFIG"
		echo "$CONFIG: written, with cabgreet start"
	else
		[ -f "$CONFIG.before-cabgreet" ] || cp "$CONFIG" "$CONFIG.before-cabgreet"
		# (the command of [default_session], whatever it was: tuigreet, agreety)
		sed -i '/^\[default_session\]/,/^\[/s|^[[:space:]]*command[[:space:]]*=.*|command = "cabgreet start"|' "$CONFIG"
		grep -q '^command = "cabgreet start"' "$CONFIG" || {
			echo "setup.sh: $CONFIG has no [default_session] command to change: add command = \"cabgreet start\" there"
			exit 1
		}
		echo "$CONFIG: [default_session]'s command is cabgreet start (the one before: $CONFIG.before-cabgreet)"
	fi
	"$0" cache
	echo "Restart greetd (systemctl restart greetd), or the computer, to see it."
	;;
*)
	echo "setup.sh cache|greetd"
	exit 2
	;;
esac
