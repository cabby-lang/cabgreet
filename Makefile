# Cabgreet: a login screen for greetd, in Cabpatch, in cabbar's look.
#
#   make             cabgreet, compiled
#   make check       type- and ownership-check it, and its style
#   make test        its card, by a script, with a stand-in for greetd; and,
#                    with Cabpatch and cabbar here, the whole login screen
#                    with no screen (needs python3; wtype for the second)
#   sudo make install     into $(PREFIX)/bin, and /var/cache/cabgreet (what's
#                    remembered: who logged in last) for greetd's user
#   sudo make setup  greetd told to use it: /etc/greetd/config.toml's
#                    default_session command (the one before kept)
#   sudo make uninstall   takes it out again (not greetd's config: see setup.sh)
#
# Needs Cabby 1.88.6 or newer, Cabpatch and cabbar (with `cabbar greeter`),
# and greetd.

CABBY   ?= cabby
PREFIX  ?= /usr/local
SOURCES := $(wildcard src/*.cby)

all: cabgreet

cabgreet: $(SOURCES)
	$(CABBY) -c src/cabgreet.cby -o $@

check:
	$(CABBY) --check src/cabgreet.cby
	$(CABBY) --style src/cabgreet.cby

test: cabgreet
	tests/run.sh ./cabgreet

install: cabgreet
	install -Dm755 cabgreet $(DESTDIR)$(PREFIX)/bin/cabgreet
	install -Dm644 settings $(DESTDIR)/etc/cabgreet/settings.example
	[ -f $(DESTDIR)/etc/cabgreet/settings ] || install -Dm644 settings $(DESTDIR)/etc/cabgreet/settings
	./setup.sh cache $(DESTDIR)

setup:
	./setup.sh greetd

uninstall:
	rm -f $(DESTDIR)$(PREFIX)/bin/cabgreet

clean:
	rm -f cabgreet

.PHONY: all check test install setup uninstall clean

# A newer Cabby: the programs built again with it. Each carries Cabby's
# runtime inside it, so a fix in Cabby (a library's, the gui's) reaches a
# program only when it's built again, not when only Cabby is.
CABBY_BUILT := $(firstword $(shell command -v $(CABBY) 2>/dev/null))
cabgreet: $(CABBY_BUILT)
