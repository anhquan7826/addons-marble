DESTDIR ?=

TOPOLOGY_COMMIT := 592149f12d1606ba905f4a70dfa4d436c3aac160
TOPOLOGY_SHA512 := 1bf6081c4140806ebb8096124756cd6e6f0303f444770168ac9ce45783eab5f2c75395c8ac5df97fb63ba4df2c6938d0751fe2221e0d7d2b14cf141904502f25
TOPOLOGY_URL    := https://github.com/linux-msm/audioreach-topology/archive/$(TOPOLOGY_COMMIT).tar.gz
TOPOLOGY_WORK   := $(CURDIR)/.work/audioreach-topology-$(TOPOLOGY_COMMIT)
TOPOLOGY_TAR    := $(TOPOLOGY_WORK).tar.gz
TOPOLOGY_M4     := $(CURDIR)/SM7475-Xiaomi-Marble.m4
TOPOLOGY_CONF   := $(CURDIR)/.work/SM7475-Xiaomi-Marble.conf
TOPOLOGY_BIN    := $(CURDIR)/SM7475-Xiaomi-Marble-tplg.bin

.PHONY: all clean build install uninstall

all: install

$(TOPOLOGY_TAR):
	@mkdir -p "$(CURDIR)/.work"
	@echo "Downloading audioreach-topology $(TOPOLOGY_COMMIT)"
	@curl --fail --location --silent --show-error "$(TOPOLOGY_URL)" --output "$@.tmp"
	@printf '%s  %s\n' "$(TOPOLOGY_SHA512)" "$@.tmp" | sha512sum --check --status || { \
		printf '%s\n' 'audioreach-topology checksum verification failed' >&2; \
		rm -f "$@.tmp"; \
		exit 1; \
	}
	@mv "$@.tmp" "$@"

$(TOPOLOGY_WORK)/.extracted: $(TOPOLOGY_TAR)
	@mkdir -p "$(TOPOLOGY_WORK)"
	@tar -xzf "$(TOPOLOGY_TAR)" --strip-components=1 -C "$(TOPOLOGY_WORK)"
	@touch "$@"

$(TOPOLOGY_BIN): $(TOPOLOGY_M4) $(TOPOLOGY_WORK)/.extracted
	@echo "Compiling SM7475-Xiaomi-Marble-tplg.bin"
	@command -v m4 >/dev/null 2>&1 || { echo "Missing required tool: m4" >&2; exit 1; }
	@command -v alsatplg >/dev/null 2>&1 || { echo "Missing required tool: alsatplg (install alsa-utils)" >&2; exit 1; }
	@m4 -I "$(TOPOLOGY_WORK)" "$(TOPOLOGY_M4)" > "$(TOPOLOGY_CONF)"
	@alsatplg -c "$(TOPOLOGY_CONF)" -o "$(TOPOLOGY_BIN)"

build: $(TOPOLOGY_BIN)

install: $(TOPOLOGY_BIN)
	@echo "Installing generic firmware (halhadus / sm7475)"
	install -Dm644 "$(CURDIR)/qcom/a730_sqe.fw" "$(DESTDIR)/lib/firmware/qcom/a730_sqe.fw"
	install -Dm644 "$(CURDIR)/qcom/gmu_gen70000.bin" "$(DESTDIR)/lib/firmware/qcom/gmu_gen70000.bin"
	install -Dm644 "$(TOPOLOGY_BIN)" "$(DESTDIR)/lib/firmware/qcom/sm8450/SM7475-Xiaomi-Marble-tplg.bin"
	install -Dm644 "$(CURDIR)/topology.LICENSE" "$(DESTDIR)/usr/share/licenses/firmware-xiaomi-marble/topology.LICENSE"
	install -Dm644 "$(CURDIR)/qca/"* -t "$(DESTDIR)/lib/firmware/qca"
	mkdir -p "$(DESTDIR)/lib/firmware/ath11k"
	cp -a "$(CURDIR)/ath11k/WCN6855" "$(DESTDIR)/lib/firmware/ath11k/"

uninstall:
	@echo "Uninstalling generic firmware"
	rm -f "$(DESTDIR)/lib/firmware/qcom/a730_sqe.fw" "$(DESTDIR)/lib/firmware/qcom/gmu_gen70000.bin"
	rm -f "$(DESTDIR)/lib/firmware/qcom/sm8450/SM7475-Xiaomi-Marble-tplg.bin"
	rm -f "$(DESTDIR)/usr/share/licenses/firmware-xiaomi-marble/topology.LICENSE"
	for f in "$(CURDIR)/qca/"*; do rm -f "$(DESTDIR)/lib/firmware/qca/$${f##*/}"; done
	rm -rf "$(DESTDIR)/lib/firmware/ath11k/WCN6855"

clean:
	@echo "Cleaning generic firmware build artifacts"
	rm -rf "$(CURDIR)/.work" "$(TOPOLOGY_BIN)"
