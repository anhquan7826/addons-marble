TWEAKS := audio bluetooth display haptics misc modem network sensor tools
TWEAKS_DIR := tweaks

DESTDIR ?=

SUBDIRS := $(addprefix $(TWEAKS_DIR)/,$(TWEAKS))

.PHONY: build install uninstall clean

build:
	@set -e; for dir in $(SUBDIRS); do \
		$(MAKE) -C "$$dir" build \
			DESTDIR="$(DESTDIR)"; \
	done

install:
	@set -e; for dir in $(SUBDIRS); do \
		$(MAKE) -C "$$dir" install \
			DESTDIR="$(DESTDIR)"; \
	done

uninstall:
	@set -e; for dir in $(SUBDIRS); do \
		$(MAKE) -C "$$dir" uninstall \
			DESTDIR="$(DESTDIR)"; \
	done

clean:
	@set -e; for dir in $(SUBDIRS); do \
		$(MAKE) -C "$$dir" clean \
			DESTDIR="$(DESTDIR)"; \
	done
