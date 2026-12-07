# Changelog

All notable changes to this project will be documented in this file.

## [1.0.0] - 2026-12-07

### Added
- Isolated `uhttpd` web server (`procd` service on `br-lan:2018`) without touching system `nginx` or LuCI/Lua packages.
- `ucode` CGI backend (`/cgi-bin/api`) with zero external runtime dependencies.
- Password authentication (configured on first launch), salted SHA-256 hashing, `HttpOnly; SameSite=Strict` cookies, and brute-force rate limiting.
- Visual strategy builder for `/opt/zapret2/config`:
  - Core parameters editor (`NFQWS2_ENABLE`, `INIT_APPLY_FW`, `MODE_FILTER`, ports, packet counts, `AUTOHOSTLIST_*`).
  - Global `--blob=...` editor with fake-blob picker from `/opt/zapret2/files/fake/`.
  - Per-`--new` block cards (enable/disable, reorder, clone, delete, filter/target/args parsing).
  - Raw config editor + automatic backups and one-click rollback.
- Domain list manager (`zapret-hosts-user.txt`, `zapret-hosts-user-exclude.txt`) with URL normalization, deduplication, comment preservation, and `v2rayA` (`RoutingA` / Xray) proxy overlap highlighting.
- IP list manager:
  - `ipset-all.txt` statistics, fast IPv4/domain CIDR lookup (`awk`), manual update with `v2rayA` proxy fallback, and weekly `cron` toggle.
  - `zapret-ip-exclude.txt` editor with backups and rollback.
- Quick domain diagnostics (`nslookup` + `curl` + list/v2rayA trace) and `logread` / `init.d` status viewer.
- Dark/Light theme switcher, RU/EN localization, and Markdown debug snapshot export (`Debug MD`).
- Self-contained `install.sh` and clean `uninstall.sh` with `/etc/sysupgrade.conf` integration.
