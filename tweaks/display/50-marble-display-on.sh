#!/bin/sh
# The first panel enable currently needs a blank/unblank cycle during initramfs display setup.
fb=/sys/class/graphics/fb0/blank
if [ -w "$fb" ]; then
	printf 1 > "$fb"
	sleep 1
	printf 0 > "$fb"
	sleep 1
fi
