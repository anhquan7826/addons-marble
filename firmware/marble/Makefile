DESTDIR ?=
TARGET_DIR := $(DESTDIR)/lib/firmware/qcom/sm7475/xiaomi/marble

VOICE_COMMIT := 8016413cda4f8acf340754ce3d09251fa37e12da
VOICE_SHA512 := 448855ef7e41b945676194ffda422e680f99d31d799e29b6e6d7e571f0347e2a2308f2420f7b7902c8f6023b133e4ceba680c352365cffb681813a398c8a317f
VOICE_URL    := https://raw.githubusercontent.com/Halhadus/marble-call-audio/$(VOICE_COMMIT)/firmware/qcom/marble-voice-active.bin
VOICE_BIN    := $(CURDIR)/voice.bin

.PHONY: all clean build install uninstall

all: install

$(VOICE_BIN):
	@echo "Downloading voice.bin from Halhadus/marble-call-audio"
	@curl --fail --location --silent --show-error "$(VOICE_URL)" --output "$@.tmp"
	@printf '%s  %s\n' "$(VOICE_SHA512)" "$@.tmp" | sha512sum --check --status || { \
		printf '%s\n' 'voice.bin checksum verification failed' >&2; \
		rm -f "$@.tmp"; \
		exit 1; \
	}
	@mv "$@.tmp" "$@"

build: $(VOICE_BIN)

install: $(VOICE_BIN)
	@echo "Installing marble firmware (halhadus / sm7475)"
	install -Dm644 "$(CURDIR)/a730_zap.mbn" -t "$(TARGET_DIR)"
	install -Dm644 \
		"$(CURDIR)"/adsp.* \
		"$(CURDIR)"/adspr.jsn \
		"$(CURDIR)"/adspua.jsn \
		"$(CURDIR)"/battmgr.jsn \
		"$(CURDIR)"/cdsp.* \
		"$(CURDIR)"/cdspr.jsn \
		-t "$(TARGET_DIR)"
	install -Dm644 "$(CURDIR)/aw88263s_acf.bin" -t "$(TARGET_DIR)"
	install -Dm644 "$(CURDIR)/voice.bin" -t "$(TARGET_DIR)"
	install -Dm644 "$(CURDIR)/vpu20_4v.mbn" -t "$(TARGET_DIR)"
	install -Dm644 "$(CURDIR)/modem."* "$(CURDIR)/modemr.jsn" "$(CURDIR)/ipa_fws."* -t "$(TARGET_DIR)"
	cp -a "$(CURDIR)/modem_pr" "$(TARGET_DIR)/"
	install -Dm644 "$(CURDIR)"/slpi.* "$(CURDIR)"/slpir.jsn "$(CURDIR)"/slpius.jsn -t "$(TARGET_DIR)"

uninstall:
	@echo "Uninstalling marble firmware (halhadus / sm7475)"
	for f in "$(CURDIR)"/*; do \
		[ "$${f##*/}" = Makefile ] || rm -rf "$(TARGET_DIR)/$${f##*/}"; \
	done

clean:
	@echo "Cleaning marble firmware fetched artifacts"
	rm -f "$(VOICE_BIN)"
