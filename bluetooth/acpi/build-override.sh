#!/bin/bash
# Build the ACPI DSDT override that lets Linux see the Bluetooth chip on a MacBook8,1.
#
# It takes this machine's own DSDT, makes two changes, and packs the result into an
# early-initrd cpio archive:
#   1. URT0.SSDC._STA returns Zero, so the SSD debug port no longer claims the UART
#      that the Bluetooth chip (URT0.BLTH) sits on.
#   2. The table's OEM revision goes up by one. Linux ignores an override whose
#      revision is not higher than the firmware's.
#
# Usage: build-override.sh [-i DSDT.aml] [-o acpi_override.cpio]
#   -i  DSDT to start from (default: /sys/firmware/acpi/tables/DSDT, needs root)
#   -o  output archive      (default: ./acpi_override.cpio)
#
# Running it on a machine that already boots with the override is fine: the live
# table is then already patched, and the script just repacks it unchanged.
set -euo pipefail

in=/sys/firmware/acpi/tables/DSDT
out=$PWD/acpi_override.cpio
while getopts i:o: opt; do
	case $opt in
	i) in=$OPTARG ;;
	o) out=$OPTARG ;;
	*) echo "usage: $0 [-i DSDT.aml] [-o acpi_override.cpio]" >&2; exit 2 ;;
	esac
done

for tool in iasl cpio awk; do
	command -v "$tool" >/dev/null || { echo "missing '$tool' (sudo apt install acpica-tools cpio)" >&2; exit 1; }
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if [ -r "$in" ]; then cat "$in" > "$work/dsdt.dat"; else sudo cat "$in" > "$work/dsdt.dat"; fi

(cd "$work" && iasl -d dsdt.dat >decompile.log 2>&1) || { cat "$work/decompile.log" >&2; exit 1; }

grep -q '"APPLE ", "MacBook"' "$work/dsdt.dsl" || { echo "this DSDT is not an Apple MacBook table; refusing" >&2; exit 1; }
grep -q 'Device (SSDC)' "$work/dsdt.dsl"       || { echo "no URT0.SSDC device in this DSDT; nothing to do" >&2; exit 1; }

awk '
	# Inside Device (SSDC), make the first Return of its _STA method return Zero.
	/Device \(SSDC\)/          { in_ssdc = 1 }
	in_ssdc && /Method \(_STA/ { in_sta = 1 }
	in_sta && /Return \(/ {
		if ($0 !~ /Return \(Zero\)/) { sub(/Return \(.*\)/, "Return (Zero)"); patched = 1 }
		in_ssdc = 0; in_sta = 0; seen = 1
	}
	{ print }
	END {
		if (!seen) { print "could not find SSDC._STA" > "/dev/stderr"; exit 1 }
		if (patched) print "yes" > "'"$work/patched"'"
	}
' "$work/dsdt.dsl" > "$work/dsdt-override.dsl"

# Bump the OEM revision only when the table was actually changed.
if [ -e "$work/patched" ]; then
	old=$(sed -n 's/^DefinitionBlock.*\(0x[0-9A-Fa-f]\{8\}\))$/\1/p' "$work/dsdt-override.dsl")
	[ -n "$old" ] || { echo "could not read the OEM revision" >&2; exit 1; }
	new=$(printf '0x%08X' $((old + 1)))
	sed -i "/^DefinitionBlock/s/$old)\$/$new)/" "$work/dsdt-override.dsl"
	echo "patched SSDC._STA; OEM revision $old -> $new" >&2
else
	echo "table was already patched; repacking it as is" >&2
fi

echo "changes against the input table:" >&2
diff "$work/dsdt.dsl" "$work/dsdt-override.dsl" >&2 || true

(cd "$work" && iasl -p dsdt-override dsdt-override.dsl >compile.log 2>&1) || { tail -30 "$work/compile.log" >&2; exit 1; }

mkdir -p "$work/cpio/kernel/firmware/acpi"
cp "$work/dsdt-override.aml" "$work/cpio/kernel/firmware/acpi/dsdt.aml"
(cd "$work/cpio" && find kernel | cpio --quiet -H newc --create --owner=0:0) > "$out"

echo "wrote $out" >&2
