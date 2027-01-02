#!/bin/sh
# Cabgreet's tests, with no screen: its login card, typed into and clicked
# by a script, talking to a stand-in for greetd (fake_greetd.py) that lets
# anyone in whose password is "right". Two people, two sessions:
#
#  - the people listed; typing narrows them; Enter asks for the password
#  - a wrong one: greetd told, the card says so, and it's asked again
#  - Right changes the session; the right password: greetd told to start
#    it, Cabpatch told to end, and who it was and their session remembered
#  - with that remembered, the next time: the same one chosen
#
# Then, with Cabpatch, cabbar and wtype here, the whole login screen with
# no screen (Cabpatch headless): `cabgreet start` as greetd starts it, the
# bar and the card shown, a login typed (by wtype, a keyboard of its own),
# greetd told to start the session, and Cabpatch ended.
#
#   tests/run.sh ./cabgreet [where-to-put-the-pictures]
set -eu

CABGREET=${1:-./cabgreet}
case $CABGREET in /*) ;; *) CABGREET=$PWD/$CABGREET ;; esac
SHOTS=${2:-}
HERE=$(cd "$(dirname "$0")" && pwd)
command -v python3 >/dev/null || { echo "run.sh: needs python3 (the stand-in for greetd)"; exit 1; }

T=$(mktemp -d)
FAKE=
finish() {
	[ -n "$FAKE" ] && kill "$FAKE" 2>/dev/null || true
	rm -rf "$T"
}
trap finish EXIT
fail() { echo "FAIL: $*"; [ -f "$T/greetd.log" ] && { echo "--- greetd was told"; cat "$T/greetd.log"; }; exit 1; }
shot() { [ -n "$SHOTS" ] && echo "shot $SHOTS/$1.png;" || true; }

export LANG=C.UTF-8 SDL_VIDEO_DRIVER=offscreen
export CABGREET_PASSWD=$T/passwd CABGREET_SESSIONS=$T/sessions CABGREET_CACHE=$T/cache
export CABGREET_FINISH="touch $T/finished" GREETD_SOCK=$T/greetd.sock
cat >"$T/passwd" <<'P'
root:x:0:0:root:/root:/bin/bash
greeter:x:964:964::/:/usr/bin/nologin
tom:x:1000:1000:Thomas Paul Whalan,,,:/home/tom:/bin/bash
ana:x:1001:1001:Ana:/home/ana:/bin/zsh
nobody:x:65534:65534:Nobody:/:/usr/sbin/nologin
P
mkdir -p "$T/sessions" "$T/cache"
# (a sway of its own, on PATH: what greetd would start, run below as it would)
mkdir -p "$T/bin" "$T/home"
printf '#!/bin/sh\necho "sway here: $*"\n' >"$T/bin/sway"
chmod +x "$T/bin/sway"
export PATH="$T/bin:$PATH"
printf '[Desktop Entry]\nName=Cabpatch\nExec=cabpatch\nType=Application\n' >"$T/sessions/cabpatch.desktop"
printf '[Desktop Entry]\nName=Sway\nExec=sway --unsupported-gpu\nType=Application\n' >"$T/sessions/sway.desktop"
python3 "$HERE/fake_greetd.py" "$T/greetd.sock" "$T/greetd.log" &
FAKE=$!
n=0
until [ -S "$T/greetd.sock" ]; do
	[ "$n" -lt 50 ] || fail "the stand-in for greetd didn't start"
	sleep 0.1
	n=$((n + 1))
done

card() {
	Out=$(CABBY_GUI_SCRIPT="wait 200; $1 close" "$CABGREET" 2>&1 || true)
	case $Out in *panic*) fail "the card stopped: $Out" ;; esac
	echo "$Out"
}

# the people, narrowed by typing ("ana"); Enter: the password asked for; a wrong one
card "$(shot people) text ana; wait 50; $(shot narrowed) press-key Return; wait 50; $(shot password) caps on; text wro; wait 50; $(shot caps-lock) caps off; text ng; press-key Return; wait 100; $(shot wrong) wait 500;" >/dev/null
grep -q "^begin ana" "$T/greetd.log" || fail "typing ana and Enter: Ana's login begun"
grep -q "^answer wrong" "$T/greetd.log" || fail "the wrong password given"
[ "$(grep -c '^begin ana' "$T/greetd.log")" = 2 ] || fail "after a wrong password, asked again"
[ ! -f "$T/finished" ] || fail "a wrong password: nothing started"
echo "ok   the people, narrowed by typing; Enter asks for the password; a wrong one asked again"

# the right one, with the other session
: >"$T/greetd.log"
card "text ana; press-key Return; wait 50; press-key Right; text right; wait 50; $(shot session) press-key Return; wait 200;" >"$T/card.log"
grep -q "told greetd: .*start_session" "$T/card.log" || fail "what greetd was told, said in the log"
grep -q "greetd said: .*success" "$T/card.log" || fail "what greetd answered, said in the log"
! grep -q "\"right\"" "$T/card.log" || fail "the password never in the log"
grep -q '^answer right' "$T/greetd.log" || fail "the right password given"
grep -q "exec [^ ]*sway --unsupported-gpu" "$T/greetd.log" || fail "greetd told to start Sway"
grep -q 'XDG_CURRENT_DESKTOP=sway' "$T/greetd.log" || fail "the session's desktop said"
[ -f "$T/finished" ] || fail "Cabpatch told to end"
grep -q "^last	ana" "$T/cache/remembered" || fail "who logged in remembered"
grep -q "^ana	Sway" "$T/cache/remembered" || fail "their session remembered"
grep -q "exec $T/bin/sway" "$T/greetd.log" || fail "the session's program by its whole path"
# what greetd was told to start, started as greetd starts it: the words
# joined with spaces, after `exec`, run by /bin/sh -c (and its output kept)
python3 -c 'import json,sys; l=[x for x in open(sys.argv[1]) if x.startswith("start ")][0]; print("exec " + " ".join(json.JSONDecoder().raw_decode(l[6:])[0]))' "$T/greetd.log" >"$T/session.sh"
HOME=$T/home XDG_STATE_HOME= sh "$T/session.sh"
grep -q "sway here: --unsupported-gpu" "$T/home/.local/state/cabgreet/session.log" || fail "the session's output kept in session.log: $(cat "$T/home/.local/state/cabgreet/session.log" 2>&1)"
HOME=$T/home XDG_STATE_HOME= sh "$T/session.sh"
[ -f "$T/home/.local/state/cabgreet/session.log.old" ] || fail "the session's log before kept as session.log.old"
# a home it can't write in: the session started all the same, its log in /tmp
rm -f "/tmp/cabgreet-session-$(id -u).log"
: >"$T/not-a-folder"
HOME=$T/not-a-folder XDG_STATE_HOME= sh "$T/session.sh"
grep -q "sway here: --unsupported-gpu" "/tmp/cabgreet-session-$(id -u).log" || fail "a home that can't be written in: the session started, its log in /tmp"
rm -f "/tmp/cabgreet-session-$(id -u).log"
echo "ok   the right password, Right for Sway: started, Cabpatch told to end, and remembered"

# next time: Ana chosen, Sway hers
: >"$T/greetd.log"
rm -f "$T/finished"
card "$(shot again) press-key Return; wait 50; text right; press-key Return; wait 200;" >/dev/null
grep -q "^begin ana" "$T/greetd.log" || fail "the one last time chosen first"
grep -q 'exec [^ ]*sway' "$T/greetd.log" || fail "with her session"
echo "ok   the next time: the one who logged in last chosen, with their session"

# ---- the whole login screen, in Cabpatch with no screen
if ! command -v cabpatch >/dev/null || ! command -v cabbar >/dev/null || ! command -v wtype >/dev/null; then
	echo "skip the whole login screen (it needs cabpatch, cabbar and wtype)"
	echo "all passed"
	exit 0
fi
: >"$T/greetd.log"
rm -f "$T/remembered"
export XDG_RUNTIME_DIR=$T/run
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_HEADLESS_OUTPUTS=1 WLR_LIBINPUT_NO_DEVICES=1
export SDL_VIDEO_DRIVER=wayland CABPATCH_LOG=- HOME=$T/home CABGREET_SETTINGS=$T/settings
unset CABGREET_FINISH WAYLAND_DISPLAY DISPLAY CABPATCH_SOCKET
mkdir -p "$HOME"
printf 'wallpaper %s/wall.png\n' "$HERE" >"$T/settings"
LIBGL_ALWAYS_SOFTWARE=1 "$CABGREET" start >"$T/screen.log" 2>&1 &
SCREEN=$!
export WAYLAND_DISPLAY=wayland-0
msg() { cabpatch msg "$@" 2>/dev/null || true; }
n=0
until msg layers | grep -q '^cabgreet top' && msg layers | grep -q '^cabbar top'; do
	[ "$n" -lt 300 ] || { cat "$T/screen.log" "$T/cache/greeter.log"; fail "the login screen: the card and the bar: $(msg layers)"; }
	sleep 0.1
	n=$((n + 1))
done
msg layers | grep -q '^cabgreet top .* keyboard' || fail "the card has the keys: $(msg layers)"
# (the look written where the login screen's programs read it: its own
# folder, not the greeter user's home, which Arch's is /)
grep -q "^accent" "$XDG_RUNTIME_DIR/cabgreet/config/cabby/look" 2>/dev/null || fail "the look written in cabgreet's own folder ($(ls -R "$XDG_RUNTIME_DIR/cabgreet" 2>&1 | head -20))"
echo "ok   cabgreet start: Cabpatch, cabbar's login bar, and the card with the keys ($(msg layers | tr '\n' ';'))"
sleep 1
[ -n "$SHOTS" ] && command -v grim >/dev/null && grim "$SHOTS/screen.png" 2>/dev/null || true
# (a wtype that only waits, first: with no keyboard of its own here,
# Cabpatch's first keyboard is wtype's, and if that comes with a key already
# held, SDL 3.2 (Debian stable's) looks the key up before it's been told the
# layout, and crashes; a keyboard with nothing held, first, and it's told)
wtype -s 100
sleep 0.3
wtype -d 30 ana
sleep 0.3
wtype -k Return
sleep 0.5
[ -n "$SHOTS" ] && command -v grim >/dev/null && grim "$SHOTS/screen-password.png" 2>/dev/null || true
wtype -d 30 right
sleep 0.3
wtype -k Return
n=0
while kill -0 "$SCREEN" 2>/dev/null; do
	[ "$n" -lt 150 ] || { cat "$T/screen.log" "$T/cache/greeter.log"; fail "logged in: Cabpatch ended, and cabgreet start with it"; }
	sleep 0.1
	n=$((n + 1))
done
grep -q '^begin ana' "$T/greetd.log" || { cat "$T/screen.log" "$T/cache/greeter.log"; fail "typed in the login screen: Ana's login begun"; }
grep -q '^start \["/bin/sh", "-c", .*exec [^ ]*sway' "$T/greetd.log" || fail "typed in the login screen: greetd told to start her session"
grep -q "told greetd: .*start_session" "$T/cache/greeter.log" || fail "the login screen's log: what greetd was told"
grep -q "Cabpatch ended" "$T/cache/greeter.log" || fail "the login screen's log: Cabpatch's end"
! grep -q "\"right\"" "$T/cache/greeter.log" || fail "the password never in the login screen's log"
echo "ok   a login typed in the login screen: greetd told to start the session, and the login screen gone"
echo "all passed"
