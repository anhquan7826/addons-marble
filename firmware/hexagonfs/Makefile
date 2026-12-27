DESTDIR ?=
SENSORS_DIR := $(CURDIR)/sm7475/Xiaomi/marble/sensors

.PHONY: all clean build install uninstall

all: install

build:
	@if command -v sscregistrygen >/dev/null 2>&1; then \
		echo "Regenerating SSC sensor registry via sensor-registry.py"; \
		rm -rf "$(CURDIR)/.work/registry"; \
		mkdir -p "$(CURDIR)/.work"; \
		python3 "$(CURDIR)/sensor-registry.py" "$(SENSORS_DIR)" "$(CURDIR)/.work/registry"; \
		rm -rf "$(SENSORS_DIR)/registry"; \
		cp -a "$(CURDIR)/.work/registry" "$(SENSORS_DIR)/registry"; \
	else \
		echo "sscregistrygen not found; using existing pre-generated registry in $(SENSORS_DIR)/registry"; \
	fi

install:
	@echo "Installing hexagonfs firmware (halhadus / sm7475)"
	mkdir -p "$(DESTDIR)/usr/share/qcom"
	find "$(CURDIR)" -mindepth 1 -maxdepth 1 ! -name Makefile ! -name sensor-registry.py ! -name .work -exec cp -a {} "$(DESTDIR)/usr/share/qcom" \;

uninstall:
	@echo "Uninstalling hexagonfs firmware"
	for f in "$(CURDIR)"/*; do \
		name="$${f##*/}"; \
		[ "$$name" = Makefile ] || [ "$$name" = sensor-registry.py ] || rm -rf "$(DESTDIR)/usr/share/qcom/$$name"; \
	done

clean:
	@echo "Cleaning hexagonfs build artifacts"
	rm -rf "$(CURDIR)/.work"
