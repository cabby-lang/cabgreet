#!/bin/sh
# What Cabgreet's tests need, on Arch: Cabby's build (with SDL 3 for gui),
# Cabpatch's (wlroots) and cabbar's, a font, Mesa's software OpenGL, python
# (the stand-in for greetd), wtype (a keyboard of its own, to type a login)
# and grim (pictures of the login screen).
set -eu
pacman -Syu --noconfirm --needed base-devel clang llvm git libffi pkgconf sdl3 \
	wlroots0.20 wayland wayland-protocols libxkbcommon ttf-dejavu mesa procps-ng dbus glib2 \
	python wtype grim
