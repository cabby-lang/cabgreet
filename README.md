# Cabgreet

A login screen for [greetd](https://sr.ht/~kennylevinsen/greetd/), written
in [Cabby](https://github.com/cabby-lang/cabby), running in
[Cabpatch](https://github.com/cabby-lang/cabpatch), in the look of
[cabbar](https://github.com/cabby-lang/cabbar). By Thomas Paul Whalan.

- **Along the top:** cabbar's bar, the login screen's version (`cabbar
  greeter`). It has the time and date in the middle, and on the right the
  power button and the status: Wi-Fi, the sound, and the battery if
  there is one. A click opens its control centre, which has the volume,
  the brightness, the battery, and Suspend, Restart and Power off. There
  are no workspaces, launcher or notifications.
- **Behind it:** a wallpaper (`/etc/greetd/current_background.jpg`, unless
  `/etc/cabgreet/settings` names another).
- **In the middle:** the login card, which looks like cabbar's launcher.
  - Everyone who can log in is listed under it. Up and Down choose, and
    typing narrows the list.
  - Enter picks someone, and the same card asks for their password.
    Their name is above it, and the session to start is below it (Left
    and Right change it).
  - Enter logs in. A wrong password shakes the card and asks again.
  - Escape goes back to the list.
  - Whoever logged in last is chosen first, with the session they used.

The people listed are the accounts in `/etc/passwd` numbered 1000 and up
that have a login shell. The sessions are the desktops installed for
Wayland (`/usr/share/wayland-sessions`), with Cabpatch first.

## Installing

Cabby, Cabpatch and cabbar need to be installed first, and greetd
(`pacman -S greetd`, or `apt install greetd`). Then:

```
make
sudo make install
sudo make setup
```

- `sudo make install` puts `cabgreet` in `/usr/local/bin` and its settings
  in `/etc/cabgreet`. It also makes `/var/cache/cabgreet` for greetd's user,
  so the login screen can remember who logged in last.
- `sudo make setup` tells greetd to use Cabgreet. It changes the `command`
  of `/etc/greetd/config.toml`'s `[default_session]` to `cabgreet start`,
  and keeps the file as it was as `config.toml.before-cabgreet`. To go
  back, put that file back.

Then restart greetd (`sudo systemctl restart greetd`), or the computer.

## Settings

`/etc/cabgreet/settings`, a line each:

```
wallpaper /etc/greetd/current_background.jpg
keyboard us
scheme mocha
```

`screen_off_after` turns the screen off when the login screen's been left
alone that many minutes (5 unless set; 0 for never), and `sleep_after` puts
the computer to sleep after that many (never unless set).

`scheme` is the login screen's colour scheme, one of Cabpatch's:
`daylight`, `mocha` (the default), `graphite`, `slate` or `i3`.

## How it works

1. greetd starts `cabgreet start` as its greeter, as its own user.
2. That writes a Cabpatch config for the login screen in its runtime
   folder and runs Cabpatch with it. The config has no keys of its own,
   and starts the wallpaper, `cabbar greeter`, and the card (`cabgreet`).
3. The card talks to greetd over its socket (`$GREETD_SOCK`). Once the
   password's right, it tells greetd which session to start, and tells
   Cabpatch to end.
4. greetd starts the session when the login screen has gone.

## When a login doesn't work

Two logs say what happened:

- **The login screen's:** `/var/cache/cabgreet/greeter.log` (the one
  before is `greeter.log.old`). It has what Cabpatch, cabbar and the card
  said, and each thing the card told greetd and what greetd answered. The
  password is never written there.
- **The session's:** `~/.local/state/cabgreet/session.log`, or
  `/tmp/cabgreet-session-UID.log` if that can't be written. It has what the
  session printed, so a desktop that ended at once says why there.

If greetd went straight back to the login screen,
`journalctl -b -u greetd` says what greetd itself thought.

## Tests

`make test` runs two sets of tests, with no screen:

- **The card on its own**, driven by a script and talking to a stand-in
  for greetd (`tests/fake_greetd.py`). It checks the list of people,
  typing to narrow it, a wrong password, a right one with the other
  session, and remembering who logged in.
- **The whole login screen**, if Cabpatch, cabbar and wtype are here.
  Cabpatch runs headless, a login is typed, and the test checks that
  greetd is told to start the session and the login screen ends.
