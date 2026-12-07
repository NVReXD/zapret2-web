#!/bin/sh
# Cron helper for automatic ipset-all.txt update
SETTINGS="/opt/zapret2-web/data/settings.json"
DEST="/opt/zapret2/ipset/ipset-all.txt"
BACKUP_DIR="/opt/zapret2-web/data/backups/ipset_all"
TMP="/tmp/zapret2-web-cron-ipset.dl"
DEFAULT_URL="https://raw.githubusercontent.com/Flowseal/zapret-discord-youtube/refs/heads/main/.service/ipset-service.txt"

URL="$DEFAULT_URL"
PROXY="socks5h://127.0.0.1:20170"
if [ -f "$SETTINGS" ] && command -v jsonfilter >/dev/null 2>&1; then
	u=$(jsonfilter -i "$SETTINGS" -e '@.ipset_url' 2>/dev/null)
	p=$(jsonfilter -i "$SETTINGS" -e '@.v2raya_proxy' 2>/dev/null)
	[ -n "$u" ] && URL="$u"
	[ -n "$p" ] && PROXY="$p"
fi

if ! curl -fsSL --connect-timeout 10 --max-time 60 -o "$TMP" "$URL" 2>/dev/null; then
	[ -n "$PROXY" ] && curl -fsSL --connect-timeout 10 --max-time 60 -x "$PROXY" -o "$TMP" "$URL" 2>/dev/null
fi

if [ -s "$TMP" ] && [ "$(grep -cE '^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}' "$TMP")" -ge 50 ]; then
	mkdir -p "$BACKUP_DIR"
	[ -f "$DEST" ] && cp -p "$DEST" "$BACKUP_DIR/$(date +%Y%m%d_%H%M%S).bak"
	mv -f "$TMP" "$DEST"
	/etc/init.d/zapret2 restart >/dev/null 2>&1
	logger -t zapret2-web "Cron updated ipset-all.txt successfully"
else
	rm -f "$TMP"
	logger -t zapret2-web "Cron failed to update ipset-all.txt"
fi
