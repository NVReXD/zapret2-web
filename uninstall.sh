#!/bin/sh
set -e

APP_DIR="/opt/zapret2-web"
INIT_SCRIPT="/etc/init.d/zapret2-web"
SYSUPGRADE_CONF="/etc/sysupgrade.conf"
CRON_FILE="/etc/crontabs/root"

echo "Stopping and disabling zapret2-web..."
if [ -x "$INIT_SCRIPT" ]; then
	"$INIT_SCRIPT" stop >/dev/null 2>&1 || true
	"$INIT_SCRIPT" disable >/dev/null 2>&1 || true
	rm -f "$INIT_SCRIPT"
fi

echo "Removing $APP_DIR and temporary files..."
rm -rf "$APP_DIR" /tmp/zapret2-web

if [ -f "$CRON_FILE" ]; then
	sed -i '/zapret2-web-ipset-update/d' "$CRON_FILE"
	/etc/init.d/cron restart >/dev/null 2>&1 || true
fi

if [ -f "$SYSUPGRADE_CONF" ]; then
	sed -i '\|/opt/zapret2-web|d' "$SYSUPGRADE_CONF"
	sed -i '\|/etc/init.d/zapret2-web|d' "$SYSUPGRADE_CONF"
fi

echo "zapret2-web has been completely removed."
