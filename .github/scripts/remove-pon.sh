#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
PATCH_FILE="$SCRIPT_DIR/remove-pon.patch"

if [ -n "${WRT_CONFIG:-}" ] && [[ "${WRT_CONFIG,,}" != *5585f* ]]; then
	echo "Skipping PON removal for config $WRT_CONFIG"
	exit 0
fi

test -f "$PATCH_FILE"

if git apply --reverse --check "$PATCH_FILE" >/dev/null 2>&1; then
	echo "PON removal source patch already applied"
else
	git apply --check "$PATCH_FILE"
	git apply "$PATCH_FILE"
	echo "Applied PON removal source patch"
fi

if [ ! -f .config ]; then
	echo "No .config yet; skipping PON package cleanup"
	exit 0
fi

# Drop explicit PON package selections so make defconfig cannot bring them back.
PON_PACKAGES=(
	airoha-pon-debug
	airoha-ponctl
	airoha-pond
	kmod-airoha-en7572
	kmod-airoha-paged-bosa
	kmod-airoha-pon-frontend
	kmod-airoha-xpon
	luci-app-pon
	luci-i18n-pon-zh-cn
)

for PKG in "${PON_PACKAGES[@]}"; do
	sed -i \
		-e "/^CONFIG_PACKAGE_${PKG}=/d" \
		-e "/^# CONFIG_PACKAGE_${PKG} is not set$/d" \
		-e "/^CONFIG_DEFAULT_${PKG}=/d" \
		-e "/^# CONFIG_DEFAULT_${PKG} is not set$/d" \
		.config
	printf '# CONFIG_PACKAGE_%s is not set\n' "$PKG" >> .config
done

sed -i \
	-e '/^CONFIG_FEED_pon_drivers=/d' \
	-e '/^# CONFIG_FEED_pon_drivers is not set$/d' \
	-e '/^CONFIG_FEED_pon_userspace=/d' \
	-e '/^# CONFIG_FEED_pon_userspace is not set$/d' \
	.config
{
	printf '# CONFIG_FEED_pon_drivers is not set\n'
	printf '# CONFIG_FEED_pon_userspace is not set\n'
} >> .config

DTS_FILE=target/linux/airoha/dts/an7581-fiberhome-hg5585f-common.dtsi

if grep -Fq 'pon0-' "$DTS_FILE"; then
	echo "PON trigger is still referenced by the HG5585F DTS" >&2
	exit 1
fi

if ! grep -Fq 'pon-tx-disable-hog' "$DTS_FILE"; then
	echo "PON TX_DISABLE GPIO hog is missing from the HG5585F DTS" >&2
	exit 1
fi

DEFAULT_OFF_COUNT=$(grep -Fc 'default-state = "off";' "$DTS_FILE" || true)
if [ "$DEFAULT_OFF_COUNT" -lt 3 ]; then
	echo "PON LEDs are not forced off in the HG5585F DTS" >&2
	exit 1
fi
if sed -n '/^define Device\/fiberhome_hg5585f-common$/,/^endef$/p' \
	target/linux/airoha/image/an7581.mk | \
	grep -Eq 'airoha-(xpon|ponctl|pond|paged-bosa)'; then
	echo "PON packages are still referenced by the HG5585F image definition" >&2
	exit 1
fi
