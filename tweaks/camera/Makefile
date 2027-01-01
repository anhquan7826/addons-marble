DESTDIR ?=
BUILDDIR := $(CURDIR)/.build
export BUILDDIR

.PHONY: all clean build install uninstall

all: build install

build:
	@echo "Building camera tweaks"
	@mkdir -p "$(BUILDDIR)"
	@$(CURDIR)/build-with-minkipc.sh

install:
	@echo "Installing camera tweaks"
	cp -a --no-preserve=ownership "$(BUILDDIR)/stage/." "$(DESTDIR)/"
	install -Dm644 "$(CURDIR)/marble-camera.conf" "$(DESTDIR)/usr/lib/modprobe.d/marble-camera.conf"
	install -Dm644 "$(CURDIR)/72-marble-camera.rules" "$(DESTDIR)/usr/lib/udev/rules.d/"
	install -Dm644 "$(CURDIR)/50-marble-camera.conf" "$(DESTDIR)/usr/share/wireplumber/wireplumber.conf.d/50-marble-camera.conf"
	install -Dm644 "$(CURDIR)/marble-camera@.service" "$(DESTDIR)/usr/lib/systemd/system/marble-camera@.service"
	install -Dm644 "$(CURDIR)/10-sensor.conf" "$(DESTDIR)/usr/lib/systemd/system/marble-camera@video43.service.d/10-sensor.conf"

uninstall:
	@echo "Uninstalling camera tweaks"
	rm -f "$(DESTDIR)/usr/lib/modprobe.d/marble-camera.conf"
	rm -f "$(DESTDIR)/usr/lib/udev/rules.d/72-marble-camera.rules"
	rm -f "$(DESTDIR)/usr/share/wireplumber/wireplumber.conf.d/50-marble-camera.conf"
	rm -f "$(DESTDIR)/usr/lib/systemd/system/marble-camera@video43.service.d/10-sensor.conf"
clean:
	@echo "Nothing to clean"