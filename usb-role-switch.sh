#!/bin/sh

fail() {
    printf 'usb-role: %s\n' "$*" >&2
    exit 1
}

configfs=/sys/kernel/config
gadget=$configfs/usb_gadget/marble-rndis
function_dir=$gadget/functions/rndis.usb0
config=$gadget/configs/c.1
unit=marble-usb-dhcp.service

set_role() {
    printf '%s\n' "$requested" > "$role_file" || fail "could not set $role_file to $requested"

    # DWC3 applies role changes asynchronously.
    remaining=5
    while :; do
        current=$(cat "$role_file") || fail "could not read $role_file"
        [ "$current" != "$requested" ] || return 0
        [ "$remaining" -gt 0 ] || fail "timed out waiting for $requested (current role: $current)"
        sleep 1 || fail "could not wait for role change"
        remaining=$((remaining - 1))
    done
}

stop_dhcp() {
    units=$(systemctl list-units --all --plain --no-legend "$unit") ||
        fail "could not check $unit"
    if [ -n "$units" ]; then
        systemctl stop "$unit" || fail "could not stop $unit"
    fi
}

unbind_gadget() {
    bound=$(cat "$gadget/UDC") || fail "could not read $gadget/UDC"
    if [ -n "$bound" ]; then
        printf '\n' > "$gadget/UDC" || fail "could not unbind the RNDIS gadget"
    fi
}

setup_rndis() {
    remaining=5
    while :; do
        set -- /sys/class/udc/*
        if [ -e "$1" ]; then
            [ "$#" -eq 1 ] || fail "multiple USB device controllers found; refusing to guess"
            udc=${1##*/}
            break
        fi
        [ "$remaining" -gt 0 ] || fail "no USB device controller appeared in peripheral mode"
        sleep 1 || fail "could not wait for a USB device controller"
        remaining=$((remaining - 1))
    done

    mkdir -p "$gadget" || fail "could not create the RNDIS gadget"
    bound=$(cat "$gadget/UDC") || fail "could not read $gadget/UDC"
    if [ -z "$bound" ]; then
        printf '0x18d1\n' > "$gadget/idVendor" || fail "could not set the gadget vendor ID"
        printf '0xd001\n' > "$gadget/idProduct" || fail "could not set the gadget product ID"
        mkdir -p "$function_dir" "$config" || fail "could not create the RNDIS function and configuration"
        if [ ! -L "$config/rndis.usb0" ]; then
            ln -s "$function_dir" "$config/rndis.usb0" || fail "could not link the RNDIS function"
        fi
        printf '%s\n' "$udc" > "$gadget/UDC" ||
            fail "could not bind RNDIS to $udc; check whether another gadget already owns it"
    else
        [ "$bound" = "$udc" ] || fail "RNDIS gadget is already bound to $bound, not $udc"
    fi

    ifname=$(cat "$function_dir/ifname") || fail "could not read the RNDIS interface name"
    [ -n "$ifname" ] || fail "the RNDIS gadget has no network interface"
    ip address replace 172.16.42.1/24 dev "$ifname" || fail "could not configure $ifname"
    ip link set dev "$ifname" up || fail "could not bring up $ifname"

    stop_dhcp
    systemd-run --quiet --collect --unit="$unit" \
        --property=Type=forking --property=RuntimeDirectory=marble-usb-dhcp \
        --property=PIDFile=/run/marble-usb-dhcp/dnsmasq.pid \
        "$dnsmasq" --conf-file=/dev/null --port=0 --interface="$ifname" \
        --except-interface=lo --bind-interfaces --leasefile-ro \
        --pid-file=/run/marble-usb-dhcp/dnsmasq.pid \
        --dhcp-range=172.16.42.10,172.16.42.50,255.255.255.0,1h \
        --dhcp-option=3 --dhcp-option=6 ||
        fail "could not start $unit; check journalctl -u $unit or switch back to host mode"
    printf 'RNDIS: %s at 172.16.42.1/24 (DHCP: 172.16.42.10-172.16.42.50)\n' "$ifname"
}

if [ "$#" -ne 1 ]; then
    fail "usage: $0 {otg|host|peripheral|device|status}"
fi

case "$1" in
    otg|host) requested=host ;;
    peripheral|device) requested=device ;;
    status) requested= ;;
    *) fail "usage: $0 {otg|host|peripheral|device|status}" ;;
esac

role_file=
for candidate in /sys/class/usb_role/*/role; do
    [ -e "$candidate" ] || continue
    [ -z "$role_file" ] || fail "multiple USB role switches found; refusing to guess"
    role_file=$candidate
done
[ -n "$role_file" ] || fail "no USB role switch found under /sys/class/usb_role"

if [ -z "$requested" ]; then
    cat "$role_file" || fail "could not read $role_file"
    exit 0
fi

[ -w "$role_file" ] || fail "$role_file is not writable; try running as root"
(
    flock -n 9 || fail "could not lock USB role switching; another switch may be in progress"

    if [ "$requested" = device ]; then
        dnsmasq=$(command -v dnsmasq) || fail "install dnsmasq for RNDIS DHCP"
        command -v ip >/dev/null || fail "install iproute2 for RNDIS networking"
        command -v systemd-run >/dev/null || fail "systemd-run is required to manage RNDIS DHCP"
        systemctl show --property=Version --value >/dev/null || fail "systemd is required to manage RNDIS DHCP"

        if ! mountpoint -q "$configfs"; then
            mount -t configfs configfs "$configfs" || fail "could not mount configfs"
        fi
        [ -d "$configfs/usb_gadget" ] || fail "configfs USB gadget support is unavailable"
        set_role
        setup_rndis
    else
        if [ -d "$gadget" ]; then
            stop_dhcp
            unbind_gadget
        fi
        set_role
    fi
    printf 'USB role: %s\n' "$requested"
) 9>/run/marble-usb-role.lock
