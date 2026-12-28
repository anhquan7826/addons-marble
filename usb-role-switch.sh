#!/bin/sh

fail() {
    printf 'usb-role: %s\n' "$*" >&2
    exit 1
}

configfs=/sys/kernel/config
gadget=$configfs/usb_gadget/marble-rndis
function_dir=$gadget/functions/rndis.usb0
config=$gadget/configs/c.1
rndis_unit=marble-usb-dhcp.service
mtp_gadget=$configfs/usb_gadget/marble-mtp
mtp_function_dir=$mtp_gadget/functions/ffs.mtp
mtp_config=$mtp_gadget/configs/c.1
ffs_mount=/dev/ffs-mtp
mtp_unit=marble-usb-mtp.service
mtp_config_file=/run/marble-usb-mtp.conf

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

stop_unit() {
    unit_name=$1
    units=$(systemctl list-units --all --plain --no-legend "$unit_name") ||
        fail "could not check $unit_name"
    if [ -n "$units" ]; then
        systemctl stop "$unit_name" || fail "could not stop $unit_name"
    fi
}

stop_dhcp() {
    stop_unit "$rndis_unit"
}

stop_mtp() {
    stop_unit "$mtp_unit"
}

unmount_ffs() {
    if mountpoint -q "$ffs_mount"; then
        fstype=$(findmnt -n -o FSTYPE --target "$ffs_mount") ||
            fail "could not inspect the filesystem mounted at $ffs_mount"
        source=$(findmnt -n -o SOURCE --target "$ffs_mount") ||
            fail "could not inspect the source mounted at $ffs_mount"
        [ "$fstype" = functionfs ] && [ "$source" = mtp ] ||
            fail "refusing to unmount an unknown filesystem at $ffs_mount"
        umount "$ffs_mount" || fail "could not unmount FunctionFS"
    fi
}

unbind_gadget() {
    gadget_path=$1
    bound=$(cat "$gadget_path/UDC") || fail "could not read $gadget_path/UDC"
    if [ -n "$bound" ]; then
        printf '\n' > "$gadget_path/UDC" || fail "could not unbind gadget $gadget_path"
    fi
}

load_module() {
    modprobe "$1" || fail "could not load kernel module $1"
}

# $1 is the gadget function module the selected mode needs.
setup_configfs() {
    if ! mountpoint -q "$configfs"; then
        mount -t configfs configfs "$configfs" || fail "could not mount configfs"
    fi
    # libcomposite provides configfs/usb_gadget when gadget support is built as modules.
    load_module libcomposite
    load_module "$1"
    [ -d "$configfs/usb_gadget" ] || fail "configfs USB gadget support is unavailable"
}

find_udc() {
    remaining=5
    while :; do
        set -- /sys/class/udc/*
        if [ -e "$1" ]; then
            [ "$#" -eq 1 ] || fail "multiple USB device controllers found; refusing to guess"
            udc=${1##*/}
            return 0
        fi
        [ "$remaining" -gt 0 ] || fail "no USB device controller appeared in peripheral mode"
        sleep 1 || fail "could not wait for a USB device controller"
        remaining=$((remaining - 1))
    done
}

# Gadgets left behind by earlier boot stages (e.g. the initramfs debug gadget) keep
# the controller after switch_root and make binding fail with EBUSY.
release_udc() {
    keep=$1
    for other in "$configfs"/usb_gadget/*; do
        [ -d "$other" ] && [ "$other" != "$keep" ] || continue
        bound=$(cat "$other/UDC") || fail "could not read $other/UDC"
        [ "$bound" = "$udc" ] || continue
        printf 'usb-role: releasing %s from gadget %s\n' "$udc" "${other##*/}" >&2
        unbind_gadget "$other"
    done
}

setup_rndis() {
    find_udc
    release_udc "$gadget"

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
    systemd-run --quiet --collect --unit="$rndis_unit" \
        --property=Type=forking --property=RuntimeDirectory=marble-usb-dhcp \
        --property=PIDFile=/run/marble-usb-dhcp/dnsmasq.pid \
        "$dnsmasq" --conf-file=/dev/null --port=0 --interface="$ifname" \
        --except-interface=lo --bind-interfaces --leasefile-ro \
        --pid-file=/run/marble-usb-dhcp/dnsmasq.pid \
        --dhcp-range=172.16.42.10,172.16.42.50,255.255.255.0,1h \
        --dhcp-option=3 --dhcp-option=6 ||
        fail "could not start $rndis_unit; check journalctl -u $rndis_unit or switch back to host mode"
    printf 'RNDIS: %s at 172.16.42.1/24 (DHCP: 172.16.42.10-172.16.42.50)\n' "$ifname"
}

resolve_mtp_storage() {
    mtp_user=${SUDO_USER:-}
    [ -n "$mtp_user" ] && [ "$mtp_user" != root ] ||
        fail "run MTP mode with sudo from the account whose files should be shared"

    mtp_uid=$(id -u "$mtp_user") || fail "could not find UID for $mtp_user"
    mtp_gid=$(id -g "$mtp_user") || fail "could not find GID for $mtp_user"
    if [ -n "$requested_storage" ]; then
        mtp_storage=$requested_storage
        case "$mtp_storage" in
            /*) ;;
            *) fail "MTP storage path must be absolute" ;;
        esac
    else
        account=$(getent passwd "$mtp_user") || fail "could not look up $mtp_user"
        mtp_storage=$(printf '%s\n' "$account" | cut -d: -f6)
    fi

    [ -n "$mtp_storage" ] || fail "no MTP storage directory was selected"
    newline='
'
    case "$mtp_storage" in
        *\"*|*"$newline"*) fail "MTP storage path cannot contain quotes or newlines" ;;
    esac
    mtp_storage=$(realpath -e "$mtp_storage") || fail "MTP storage directory does not exist"
    [ "$mtp_storage" != "/" ] || fail "refusing to expose the whole filesystem over MTP"
    [ -d "$mtp_storage" ] || fail "MTP storage path is not a directory"
    case "$mtp_storage" in
        *\"*|*"$newline"*) fail "MTP storage path cannot contain quotes or newlines" ;;
    esac
}

write_mtp_config() {
    (
        umask 077
        cat > "$mtp_config_file" <<EOF
loop_on_disconnect 1
storage "$mtp_storage" "Internal storage" "rw,uid=$mtp_uid,gid=$mtp_gid"
manufacturer "Xiaomi"
product "Marble Linux"
serial "marble-linux"
mtp_extensions "microsoft.com: 1.0; android.com: 1.0;"
interface "MTP"
perceived_device_type 0x3
usb_vendor_id 0x1D6B
usb_product_id 0x0100
usb_class 0x6
usb_subclass 0x1
usb_protocol 0x1
usb_dev_version 0x3008
usb_functionfs_mode 0x1
usb_dev_path "$ffs_mount/ep0"
usb_epin_path "$ffs_mount/ep1"
usb_epout_path "$ffs_mount/ep2"
usb_epint_path "$ffs_mount/ep3"
usb_max_packet_size 0x200
sync_when_close 0x1
EOF
    )
}

cleanup_mtp_startup() {
    stop_mtp
    unmount_ffs
    rm -f "$mtp_config_file" || fail "could not remove the temporary MTP configuration"
}

shutdown_mtp() {
    if [ -d "$mtp_gadget" ]; then
        unbind_gadget "$mtp_gadget"
    fi
    stop_mtp
    unmount_ffs
    rm -f "$mtp_config_file" || fail "could not remove the temporary MTP configuration"
}

setup_mtp() {
    find_udc
    release_udc "$mtp_gadget"
    mkdir -p "$mtp_gadget/strings/0x409" "$mtp_config/strings/0x409" "$mtp_function_dir" ||
        fail "could not create the MTP gadget"
    bound=$(cat "$mtp_gadget/UDC") || fail "could not read $mtp_gadget/UDC"
    [ -z "$bound" ] || fail "MTP gadget is already bound to $bound"

    printf '0x1d6b\n' > "$mtp_gadget/idVendor" || fail "could not set the MTP vendor ID"
    printf '0x0100\n' > "$mtp_gadget/idProduct" || fail "could not set the MTP product ID"
    printf 'Marble Linux\n' > "$mtp_gadget/strings/0x409/product" ||
        fail "could not set the MTP product string"
    printf 'Xiaomi\n' > "$mtp_gadget/strings/0x409/manufacturer" ||
        fail "could not set the MTP manufacturer string"
    printf 'marble-linux\n' > "$mtp_gadget/strings/0x409/serialnumber" ||
        fail "could not set the MTP serial number"
    printf 'MTP\n' > "$mtp_config/strings/0x409/configuration" ||
        fail "could not set the MTP configuration string"
    printf '120\n' > "$mtp_config/MaxPower" || fail "could not set MTP power"

    if [ -L "$mtp_config/ffs.mtp" ]; then
        [ "$(readlink "$mtp_config/ffs.mtp")" = "$mtp_function_dir" ] ||
            fail "the MTP configuration has an unexpected ffs.mtp link"
    elif [ -e "$mtp_config/ffs.mtp" ]; then
        fail "the MTP ffs.mtp configuration link is not a symlink"
    else
        ln -s "$mtp_function_dir" "$mtp_config/ffs.mtp" ||
            fail "could not link the MTP FunctionFS interface"
    fi

    mkdir -p "$ffs_mount" || fail "could not create the FunctionFS mount point"
    if mountpoint -q "$ffs_mount"; then
        fail "$ffs_mount is already mounted; refusing to use an unknown FunctionFS instance"
    fi
    mount -t functionfs mtp "$ffs_mount" || fail "could not mount MTP FunctionFS"
    if ! write_mtp_config; then
        unmount_ffs
        fail "could not create the MTP responder configuration"
    fi
    systemd-run --quiet --collect --unit="$mtp_unit" "$umtprd" -conf "$mtp_config_file" ||
        {
            cleanup_mtp_startup
            fail "could not start the MTP responder; check journalctl -u $mtp_unit"
        }

    remaining=5
    while :; do
        if [ -e "$ffs_mount/ep1" ] && [ -e "$ffs_mount/ep2" ] && [ -e "$ffs_mount/ep3" ]; then
            break
        fi
        if ! systemctl is-active --quiet "$mtp_unit"; then
            cleanup_mtp_startup
            fail "the MTP responder exited; check journalctl -u $mtp_unit"
        fi
        if [ "$remaining" -le 0 ]; then
            cleanup_mtp_startup
            fail "timed out waiting for the MTP responder to create its endpoints"
        fi
        sleep 1 || fail "could not wait for MTP endpoints"
        remaining=$((remaining - 1))
    done

    printf '%s\n' "$udc" > "$mtp_gadget/UDC" || {
        cleanup_mtp_startup
        fail "could not bind MTP to $udc; check whether another gadget owns the controller"
    }
    printf 'MTP: sharing %s\n' "$mtp_storage"
}

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
    fail "usage: $0 {otg|host|peripheral|device|mtp [directory]|status}"
fi

case "$1" in
    mtp)
        mode=mtp
        requested=device
        requested_storage=${2:-}
        ;;
    *)
        [ "$#" -eq 1 ] || fail "usage: $0 {otg|host|peripheral|device|mtp [directory]|status}"
        case "$1" in
            otg|host) mode=host; requested=host ;;
            peripheral|device) mode=rndis; requested=device ;;
            status) mode=status; requested= ;;
            *) fail "usage: $0 {otg|host|peripheral|device|mtp [directory]|status}" ;;
        esac
        ;;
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

    if [ "$mode" = mtp ]; then
        umtprd=$(command -v umtprd) ||
            fail "install the Marble addons to provide the MTP responder"
        command -v systemd-run >/dev/null || fail "systemd-run is required to manage the MTP responder"
        systemctl show --property=Version --value >/dev/null || fail "systemd is required to manage MTP"
        resolve_mtp_storage
        command -v modprobe >/dev/null || fail "install kmod to load USB gadget modules"
        setup_configfs usb_f_fs
        stop_dhcp
        if [ -d "$gadget" ]; then
            unbind_gadget "$gadget"
        fi
        shutdown_mtp
        set_role
        setup_mtp
    elif [ "$mode" = rndis ]; then
        dnsmasq=$(command -v dnsmasq) || fail "install dnsmasq for RNDIS DHCP"
        command -v ip >/dev/null || fail "install iproute2 for RNDIS networking"
        command -v systemd-run >/dev/null || fail "systemd-run is required to manage RNDIS DHCP"
        systemctl show --property=Version --value >/dev/null || fail "systemd is required to manage RNDIS DHCP"
        command -v modprobe >/dev/null || fail "install kmod to load USB gadget modules"

        setup_configfs usb_f_rndis
        shutdown_mtp
        stop_dhcp
        set_role
        setup_rndis
    else
        stop_dhcp
        if [ -d "$gadget" ]; then
            unbind_gadget "$gadget"
        fi
        shutdown_mtp
        set_role
    fi
    printf 'USB role: %s\n' "$requested"
) 9>/run/marble-usb-role.lock
