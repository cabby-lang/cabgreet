#!/bin/sh
# setup.sh -- what installing Cabgreet does as root:
#
#   ./setup.sh cache [DESTDIR]   /var/cache/cabgreet, greetd's user's (what's
#                                remembered: who logged in last, and with what)
#   ./setup.sh greetd            greetd told to use Cabgreet: the command of
#                                /etc/greetd/config.toml's [default_session]
#                                made `cabgreet start` (the file before kept as
#                                config.toml.before-cabgreet; put it back to undo)
#   ./setup.sh keyring           the keyring unlocked as you log in (GNOME
#                                Keyring's PAM module in /etc/pam.d/greetd,
#                                where it's installed and not there already;
#                                the file before kept as greetd.before-cabgreet)
set -eu

CONFIG=/etc/greetd/config.toml
# (CABGREET_PAM, CABGREET_PAM_MODULES: the tests' own)
PAM=${CABGREET_PAM:-/etc/pam.d/greetd}
PAM_MODULES=${CABGREET_PAM_MODULES:-/usr/lib/security /lib/security /usr/lib/x86_64-linux-gnu/security /lib/x86_64-linux-gnu/security /usr/lib/aarch64-linux-gnu/security /lib/aarch64-linux-gnu/security}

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

# whether greetd's PAM file, or one it includes, has GNOME Keyring's module
# (Debian's common-auth has it once libpam-gnome-keyring is installed)
pam_has_keyring() {
	grep -q pam_gnome_keyring "$PAM" 2>/dev/null && return 0
	Dir=$(dirname "$PAM")
	for Inc in $(sed -n 's/^[[:space:]]*@include[[:space:]]\{1,\}\([^[:space:]]*\).*/\1/p; s/^[[:space:]]*[a-z-]*[[:space:]]\{1,\}\(include\|substack\)[[:space:]]\{1,\}\([^[:space:]]*\).*/\2/p' "$PAM" 2>/dev/null); do
		grep -q pam_gnome_keyring "$Dir/$Inc" 2>/dev/null && return 0
	done
	return 1
}

case ${1:-} in
keyring)
	Module=
	for Dir in $PAM_MODULES; do
		[ -f "$Dir/pam_gnome_keyring.so" ] && { Module=$Dir/pam_gnome_keyring.so; break; }
	done
	if [ ! -f "$PAM" ]; then
		echo "$PAM: not there (is greetd installed?): the keyring not set to unlock as you log in"
	elif pam_has_keyring; then
		echo "$PAM: the keyring unlocks as you log in already"
	elif [ -z "$Module" ]; then
		echo "$PAM: GNOME Keyring's PAM module isn't installed, so the keyring won't unlock as you log in (passwords kept there, a network drive's, are asked for again): pacman -S gnome-keyring, or apt install libpam-gnome-keyring, then sudo make setup again"
	else
		[ -f "$PAM.before-cabgreet" ] || cp "$PAM" "$PAM.before-cabgreet"
		printf '\n# (cabgreet: the keyring unlocked with your password as you log in, and started)\nauth optional pam_gnome_keyring.so\nsession optional pam_gnome_keyring.so auto_start\n' >>"$PAM"
		echo "$PAM: the keyring unlocks as you log in (the one before: $PAM.before-cabgreet)"
	fi
	;;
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
	"$0" keyring
	echo "Restart greetd (systemctl restart greetd), or the computer, to see it."
	;;
*)
	echo "setup.sh cache|greetd|keyring"
	exit 2
	;;
esac
