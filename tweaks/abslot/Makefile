DESTDIR ?=
BUILDDIR := "$(CURDIR)/.build"
CFLAGS ?= -O2

.PHONY: all clean build install uninstall

all: install

build:
	@echo "Building A/B slot tool"
	mkdir -p "$(BUILDDIR)"
	$(CC) $(CFLAGS) -Wall -Wextra -std=gnu11 -o "$(BUILDDIR)/marble-abslot" "$(CURDIR)"/marble-abslot.c

install:
	@echo "Installing A/B slot tool"
	install -Dm755 "$(BUILDDIR)/marble-abslot" "$(DESTDIR)"/usr/bin/marble-abslot

uninstall:
	@echo "Uninstalling A/B slot tool"
	rm -f "$(DESTDIR)"/usr/bin/marble-abslot

clean:
	@echo "Cleaning A/B slot tool"
	rm -rf "$(BUILDDIR)"
