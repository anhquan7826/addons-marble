DESTDIR ?=
BUILDDIR := "$(CURDIR)/.build"
export BUILDDIR

.PHONY: all clean build install uninstall

all: build install

build:
	@echo "Building sensor tweaks"
	@mkdir -p "$(BUILDDIR)"
	@$(CURDIR)/build-sensor-registry.sh
	@$(CURDIR)/build-hexagonrpc.sh
	@$(CURDIR)/build-iio-sensor-proxy.sh

install: build check-iio-sensor-proxy-conflict
	cp -a --no-preserve=ownership tweaks/sensor/.work/stage/. /
	install -d "$(DESTDIR)/usr/lib/systemd/system/multi-user.target.wants"
	ln -sfn "../hexagonrpcd-sdsp.service" "$(DESTDIR)/usr/lib/systemd/system/multi-user.target.wants/hexagonrpcd-sdsp.service"
	install -Dm644 "$(CURDIR)/hexagonrpc.sysusers" "$(DESTDIR)/usr/lib/sysusers.d/hexagonrpc.conf"
	@if [ -z "$(DESTDIR)" ] && command -v systemd-sysusers >/dev/null 2>&1; then \
		systemd-sysusers /usr/lib/sysusers.d/hexagonrpc.conf; \
	fi
	install -Dm644 "$(CURDIR)/10-fastrpc.rules" "$(DESTDIR)/usr/lib/udev/rules.d/10-fastrpc.rules"
	install -Dm644 "$(CURDIR)/81-libssc-xiaomi-marble.rules" "$(DESTDIR)/usr/lib/udev/rules.d/81-libssc-xiaomi-marble.rules"
	install -Dm644 "$(CURDIR)/90-iio-sensor-proxy-ssc.rules" "$(DESTDIR)/usr/lib/udev/rules.d/90-iio-sensor-proxy-ssc.rules"
	if grep -q '^ID=debian$' /etc/os-release; then \
		install -Dm644 "$(CURDIR)/hexagonrpcd-sdsp-marble-debian.conf" "$(DESTDIR)/usr/lib/systemd/system/hexagonrpcd-sdsp.service.d/50-marble.conf"; \
	else \
		install -Dm644 "$(CURDIR)/hexagonrpcd-sdsp-marble.conf" "$(DESTDIR)/usr/lib/systemd/system/hexagonrpcd-sdsp.service.d/50-marble.conf"; \
	fi 
	install -Dm644 "$(CURDIR)/iio-sensor-proxy-marble.conf" "$(DESTDIR)/usr/lib/systemd/system/iio-sensor-proxy.service.d/50-marble.conf"

uninstall:
	@echo "Uninstalling iio-sensor-proxy $(ISP_VERSION) and libssc $(LIBSSC_VERSION)"
	rm -f "$(DESTDIR)/usr/lib/systemd/system/multi-user.target.wants/hexagonrpcd-sdsp.service"
	rm -f "$(DESTDIR)/usr/lib/sysusers.d/hexagonrpc.conf"
	rm -f "$(DESTDIR)/usr/lib/udev/rules.d/10-fastrpc.rules"
	rm -f "$(DESTDIR)/usr/lib/udev/rules.d/81-libssc-xiaomi-marble.rules"
	rm -f "$(DESTDIR)/usr/lib/udev/rules.d/90-iio-sensor-proxy-ssc.rules"
	rm -f "$(DESTDIR)/usr/lib/systemd/system/hexagonrpcd-sdsp.service.d/50-marble.conf"
	rm -f "$(DESTDIR)/usr/lib/systemd/system/iio-sensor-proxy.service.d/50-marble.conf"
	-rmdir "$(DESTDIR)/usr/lib/systemd/system/hexagonrpcd-sdsp.service.d" 2>/dev/null || true
	-rmdir "$(DESTDIR)/usr/lib/systemd/system/iio-sensor-proxy.service.d" 2>/dev/null || true

clean:
	@echo "Cleaning build artifacts"
	@rm -rf "$(BUILDDIR)"