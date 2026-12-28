DESTDIR ?=
SRCDIR := usr

.PHONY: all install uninstall

all: install

build:
	@echo "Nothing to build"

install:
	@echo "Installing firmware"
	@cd "$(CURDIR)" && find $(SRCDIR) -type f | while read -r f; do \
		install -Dm644 "$$f" "$(DESTDIR)/$$f" || exit 1; \
	done
	@cd "$(CURDIR)" && find $(SRCDIR) -type l | while read -r f; do \
		install -d "$(DESTDIR)/$$(dirname "$$f")" && \
		cp -P --remove-destination "$$f" "$(DESTDIR)/$$f" || exit 1; \
	done

uninstall:
	@echo "Uninstalling firmware"
	@cd "$(CURDIR)" && find $(SRCDIR) \( -type f -o -type l \) | while read -r f; do \
		rm -f "$(DESTDIR)/$$f"; \
	done
	@# Remove now-empty directories left behind, but never standard system dirs
	@cd "$(CURDIR)" && find $(SRCDIR) -depth -mindepth 2 -type d ! -path $(SRCDIR)/lib/firmware | while read -r d; do \
		[ -d "$(DESTDIR)/$$d" ] && rmdir --ignore-fail-on-non-empty "$(DESTDIR)/$$d"; \
	done; true

clean:
	@echo "Nothing to clean"