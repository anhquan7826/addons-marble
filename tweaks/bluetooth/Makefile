DESTDIR ?=
BUILDDIR := $(CURDIR)/.build

.PHONY: all clean build install uninstall

all: install

build:
	@echo "Building bluetooth tweaks"
	@mkdir -p "$(BUILDDIR)"
	@if [ -f "$(BUILDDIR)/mac-addr.txt" ]; then \
		mac=$$(cat "$(BUILDDIR)/mac-addr.txt") || exit 1; \
	else \
		mac=$$(python3 "$(CURDIR)/mac-addr-generator.py") || exit 1; \
		printf '%s\n' "$$mac" > "$(BUILDDIR)/mac-addr.txt" || exit 1; \
	fi; \
	if ! printf '%s\000' "$$mac" | grep -zExq '([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}'; then \
		printf '%s\n' "Invalid Bluetooth MAC address in $(BUILDDIR)/mac-addr.txt" >&2; \
		exit 1; \
	fi; \
	sed -E "s|^(ExecStart=/usr/local/bin/bt-set-public-addr )XX:XX:XX:XX:XX:XX$$|\1$$mac|" \
		"$(CURDIR)/bt-public-addr.service" > "$(BUILDDIR)/bt-public-addr.service"

install:
	@echo "Installing bluetooth tweaks"
	install -Dm755 "$(CURDIR)"/bt-set-public-addr.sh "$(DESTDIR)/usr/local/bin/bt-set-public-addr"
	install -Dm644 "$(BUILDDIR)/bt-public-addr.service" "$(DESTDIR)/etc/systemd/system/bt-public-addr.service"
	install -d "$(DESTDIR)/etc/systemd/system/multi-user.target.wants"
	ln -sfn "../bt-public-addr.service" "$(DESTDIR)/etc/systemd/system/multi-user.target.wants/bt-public-addr.service"

uninstall:
	@echo "Uninstalling bluetooth tweaks"
	rm -f "$(DESTDIR)"/usr/local/bin/bt-set-public-addr
	rm -f "$(DESTDIR)"/etc/systemd/system/bt-public-addr.service
	rm -f "$(DESTDIR)"/usr/lib/systemd/system/multi-user.target.wants/bt-public-addr.service

clean:
	@echo "Cleaning bluetooth tweaks"
	@rm -rf "$(BUILDDIR)"