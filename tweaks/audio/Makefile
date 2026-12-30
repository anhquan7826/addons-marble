DESTDIR ?=
BUILDDIR := .build

_topology_commit=592149f12d1606ba905f4a70dfa4d436c3aac160
_voice_commit=8016413cda4f8acf340754ce3d09251fa37e12da

.PHONY: all clean build install uninstall

all: install

build:
	@echo "Building audio tweaks"
	mkdir -p "$(BUILDDIR)"
	wget "https://raw.githubusercontent.com/Halhadus/marble-call-audio/$(_voice_commit)/firmware/qcom/marble-voice-active.bin" -O "$(BUILDDIR)/voice-bin.bin"
	wget "https://github.com/linux-msm/audioreach-topology/archive/$(_topology_commit).tar.gz" -O "$(BUILDDIR)/audioreach-topology.tar.gz"
	tar -xf "$(BUILDDIR)/audioreach-topology.tar.gz" -C "$(BUILDDIR)"
	m4 -I "$(BUILDDIR)/audioreach-topology-$(_topology_commit)" "$(CURDIR)/SM7475-Xiaomi-Marble.m4" > "$(BUILDDIR)/SM7475-Xiaomi-Marble.conf"
	alsatplg -c "$(BUILDDIR)/SM7475-Xiaomi-Marble.conf" -o "$(BUILDDIR)/SM7475-Xiaomi-Marble-tplg.bin"

install:
	@echo "Installing audio tweaks (halhadus / sm7475)"
	install -Dm644 "$(BUILDDIR)/voice-bin.bin" "$(DESTDIR)/usr/lib/firmware/qcom/sm7475/xiaomi/marble/voice.bin"
	install -Dm644 "$(BUILDDIR)/SM7475-Xiaomi-Marble-tplg.bin" "$(DESTDIR)/usr/lib/firmware/qcom/sm8450/SM7475-Xiaomi-Marble-tplg.bin"
	install -Dm644 "$(CURDIR)/HiFi.conf" "$(DESTDIR)/usr/share/alsa/ucm2/Qualcomm/sm8450/xiaomi-marble/HiFi.conf"
	install -Dm644 "$(CURDIR)/VoiceCall.conf" "$(DESTDIR)/usr/share/alsa/ucm2/Qualcomm/sm8450/xiaomi-marble/VoiceCall.conf"
	install -Dm644 "$(CURDIR)/marble.conf" "$(DESTDIR)/usr/share/alsa/ucm2/conf.d/sm8450/SM7475-Xiaomi-Marble.conf"

uninstall:
	@echo "Uninstalling audio tweaks"
	rm -f "$(DESTDIR)/usr/lib/firmware/qcom/sm7475/xiaomi/marble/voice.bin"
	rm -f "$(DESTDIR)/usr/lib/firmware/qcom/sm8450/SM7475-Xiaomi-Marble-tplg.bin"
	rm -f "$(DESTDIR)/usr/share/alsa/ucm2/Qualcomm/sm8450/xiaomi-marble/HiFi.conf"
	rm -f "$(DESTDIR)/usr/share/alsa/ucm2/Qualcomm/sm8450/xiaomi-marble/VoiceCall.conf"
	rm -f "$(DESTDIR)/usr/share/alsa/ucm2/conf.d/sm8450/SM7475-Xiaomi-Marble.conf"

clean:
	@echo "Cleaning audio tweaks"
	rm -rf "$(BUILDDIR)"
