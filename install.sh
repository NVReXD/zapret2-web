#!/bin/sh
set -e

APP_DIR="/opt/zapret2-web"
WWW_DIR="$APP_DIR/www"
CGI_DIR="$WWW_DIR/cgi-bin"
INIT_SCRIPT="/etc/init.d/zapret2-web"
SYSUPGRADE_CONF="/etc/sysupgrade.conf"

for cmd in uhttpd ucode curl; do
	if ! command -v "$cmd" >/dev/null 2>&1; then
		echo "ERROR: Required command '$cmd' not found!" >&2
		exit 1
	fi
done

echo "Installing Zapret2 Web to $APP_DIR..."
mkdir -p "$WWW_DIR" "$CGI_DIR" "$APP_DIR/cgi-bin" "$APP_DIR/data"

cat << 'EOF_Z2W_INIT' > "$INIT_SCRIPT"
#!/bin/sh /etc/rc.common

START=96
STOP=10
USE_PROCD=1

APP_DIR="/opt/zapret2-web"
WWW_DIR="$APP_DIR/www"
PORT="2018"
IFACE="br-lan"

get_lan_ip() {
	local ip=""
	if command -v ubus >/dev/null 2>&1 && command -v jsonfilter >/dev/null 2>&1; then
		ip=$(ubus call network.interface.lan status 2>/dev/null | jsonfilter -e '@["ipv4-address"][0].address' 2>/dev/null)
	fi
	if [ -z "$ip" ]; then
		ip=$(ip -4 -o addr show dev "$IFACE" 2>/dev/null | awk '{split($4,a,"/"); print a[1]; exit}')
	fi
	if [ -z "$ip" ]; then
		ip=$(uci -q get network.lan.ipaddr 2>/dev/null | awk '{split($1,a,"/"); print a[1]}')
	fi
	echo "${ip:-192.168.1.1}"
}

start_service() {
	local lan_ip
	lan_ip=$(get_lan_ip)

	mkdir -p "$APP_DIR/data/backups/config" \
		"$APP_DIR/data/backups/hosts" \
		"$APP_DIR/data/backups/hosts_exclude" \
		"$APP_DIR/data/backups/ip_exclude" \
		"$APP_DIR/data/backups/ipset_all" \
		"/tmp/zapret2-web/sessions"

	procd_open_instance
	procd_set_param command /usr/sbin/uhttpd -f -h "$WWW_DIR" \
		-r "Zapret2 Web" \
		-p "${lan_ip}:${PORT}" \
		-T 60 -t 60 -A 1 -N 50 -x /cgi-bin
	procd_set_param respawn 3600 5 5
	procd_set_param stdout 0
	procd_set_param stderr 1
	procd_close_instance
}

service_triggers() {
	procd_add_reload_trigger "network"
}
EOF_Z2W_INIT
chmod 755 "$INIT_SCRIPT"

cat << 'EOF_Z2W_API' > "$CGI_DIR/api"
#!/usr/bin/ucode
'use strict';

import * as fs from 'fs';

const APP_DIR = '/opt/zapret2-web';
const DATA_DIR = APP_DIR + '/data';
const BACKUP_DIR = DATA_DIR + '/backups';
const SESSION_DIR = '/tmp/zapret2-web/sessions';
const FAIL_FILE = '/tmp/zapret2-web/auth_fails';
const SETTINGS_FILE = DATA_DIR + '/settings.json';
const AUTH_FILE = DATA_DIR + '/auth.json';
const DISABLED_BLOCKS_FILE = DATA_DIR + '/disabled_blocks.json';

const Z2_DIR = '/opt/zapret2';
const Z2_CONFIG = Z2_DIR + '/config';
const Z2_INIT = '/etc/init.d/zapret2';
const Z2_IPSET_DIR = Z2_DIR + '/ipset';
const Z2_FAKE_DIR = Z2_DIR + '/files/fake';

const DEFAULT_IPSET_URL = 'https://raw.githubusercontent.com/Flowseal/zapret-discord-youtube/refs/heads/main/.service/ipset-service.txt';
const CRON_FILE = '/etc/crontabs/root';
const CRON_MARKER = '# zapret2-web-ipset-update';

const LIST_FILES = {
	hosts_user: Z2_IPSET_DIR + '/zapret-hosts-user.txt',
	hosts_exclude: Z2_IPSET_DIR + '/zapret-hosts-user-exclude.txt',
	ip_exclude: Z2_IPSET_DIR + '/zapret-ip-exclude.txt',
	ipset_all: Z2_IPSET_DIR + '/ipset-all.txt'
};

// --- Helpers ---

function ensure_dirs() {
	let dirs = [
		DATA_DIR, BACKUP_DIR,
		BACKUP_DIR + '/config',
		BACKUP_DIR + '/hosts_user',
		BACKUP_DIR + '/hosts_exclude',
		BACKUP_DIR + '/ip_exclude',
		BACKUP_DIR + '/ipset_all',
		'/tmp/zapret2-web', SESSION_DIR
	];
	for (let d in dirs) {
		if (!fs.stat(d)) fs.mkdir(d);
	}
}

function send_json(code, obj, extra_headers) {
	let status_map = {
		'200': '200 OK',
		'400': '400 Bad Request',
		'401': '401 Unauthorized',
		'403': '403 Forbidden',
		'404': '404 Not Found',
		'429': '429 Too Many Requests',
		'500': '500 Internal Server Error'
	};
	printf('Status: %s\r\n', status_map['' + code] || '200 OK');
	printf('Content-Type: application/json; charset=utf-8\r\n');
	printf('Cache-Control: no-store\r\n');
	if (extra_headers) {
		for (let h in extra_headers) {
			printf('%s\r\n', h);
		}
	}
	printf('\r\n%J\n', obj);
	exit(0);
}

function shell_quote(s) {
	return "'" + replace('' + s, "'", "'\\''") + "'";
}

function run_cmd(cmd) {
	let p = fs.popen(cmd + ' 2>&1', 'r');
	if (!p) return { code: -1, output: 'popen failed' };
	let out = p.read('all') || '';
	let rc = p.close();
	return { code: rc, output: out };
}

function now_stamp() {
	let t = localtime();
	return sprintf('%04d%02d%02d_%02d%02d%02d', t.year, t.mon, t.mday, t.hour, t.min, t.sec);
}

function sha256_str(s) {
	let res = run_cmd('printf %s ' + shell_quote(s) + ' | sha256sum');
	let m = match(res.output, /^([0-9a-f]{64})/);
	return m ? m[1] : '';
}

function random_hex(bytes) {
	let res = run_cmd('head -c ' + bytes + ' /dev/urandom | hexdump -v -e \'/1 "%02x"\'');
	return trim(res.output);
}

function url_decode(s) {
	let str = replace('' + s, /\+/g, ' ');
	return replace(str, /%([0-9a-fA-F]{2})/g, (m, h) => chr(hex(h)));
}

function parse_query(qs) {
	let res = {};
	if (!qs) return res;
	for (let pair in split(qs, '&')) {
		let idx = index(pair, '=');
		if (idx < 0) continue;
		let k = url_decode(substr(pair, 0, idx));
		let v = url_decode(substr(pair, idx + 1));
		res[k] = v;
	}
	return res;
}

function read_body_json() {
	let len = int(getenv('CONTENT_LENGTH') || 0);
	if (len <= 0) return {};
	let raw = fs.stdin.read(len);
	if (!raw) return {};
	try {
		return json(raw);
	} catch (e) {
		return null;
	}
}

function get_cookie(name) {
	let c = getenv('HTTP_COOKIE') || '';
	for (let part in split(c, ';')) {
		let p = trim(part);
		let eq = index(p, '=');
		if (eq > 0 && substr(p, 0, eq) == name) {
			return substr(p, eq + 1);
		}
	}
	return null;
}

// --- Settings & Auth ---

function load_settings() {
	let def = {
		ipset_url: DEFAULT_IPSET_URL,
		v2raya_proxy: 'socks5h://127.0.0.1:20170',
		max_backups: 3
	};
	let raw = fs.readfile(SETTINGS_FILE);
	if (!raw) return def;
	try {
		let s = json(raw);
		return {
			ipset_url: s.ipset_url || def.ipset_url,
			v2raya_proxy: s.v2raya_proxy || def.v2raya_proxy,
			max_backups: int(s.max_backups || def.max_backups)
		};
	} catch (e) {
		return def;
	}
}

function save_settings(s) {
	fs.writefile(SETTINGS_FILE, sprintf('%J\n', s));
}

function load_auth() {
	let raw = fs.readfile(AUTH_FILE);
	if (!raw) return null;
	try {
		return json(raw);
	} catch (e) {
		return null;
	}
}

function set_password(pw) {
	let salt = random_hex(16);
	let hash = sha256_str(salt + ':' + pw);
	fs.writefile(AUTH_FILE, sprintf('%J\n', { salt: salt, hash: hash }));
	run_cmd('chmod 600 ' + shell_quote(AUTH_FILE));
}

function verify_password(pw) {
	let auth = load_auth();
	if (!auth) return false;
	return sha256_str(auth.salt + ':' + pw) == auth.hash;
}

function check_session() {
	let sid = get_cookie('z2w_sid');
	if (!sid || !match(sid, /^[0-9a-f]{32,64}$/)) return false;
	let f = SESSION_DIR + '/' + sid;
	let st = fs.stat(f);
	if (!st) return false;
	let raw = fs.readfile(f);
	let exp = int(raw || 0);
	if (exp < time()) {
		fs.unlink(f);
		return false;
	}
	return true;
}

function create_session() {
	let sid = random_hex(24);
	let exp = time() + 86400;
	fs.writefile(SESSION_DIR + '/' + sid, '' + exp);
	return sid;
}

// --- Backups ---

function make_backup(kind, filepath) {
	let st = fs.stat(filepath);
	if (!st) return;
	let bdir = BACKUP_DIR + '/' + kind;
	if (!fs.stat(bdir)) fs.mkdir(bdir);
	let ts = now_stamp();
	let dst = bdir + '/' + ts + '.bak';
	if (fs.stat(dst)) dst = bdir + '/' + ts + '_' + random_hex(2) + '.bak';
	run_cmd('cp -p ' + shell_quote(filepath) + ' ' + shell_quote(dst));

	let settings = load_settings();
	let max_b = (kind == 'ipset_all') ? 2 : (settings.max_backups || 3);
	let files = sort(filter(fs.lsdir(bdir) || [], (n) => match(n, /\.bak$/)));
	while (length(files) > max_b) {
		let oldest = shift(files);
		fs.unlink(bdir + '/' + oldest);
	}
}

function list_backups(kind) {
	let bdir = BACKUP_DIR + '/' + kind;
	let files = reverse(sort(filter(fs.lsdir(bdir) || [], (n) => match(n, /\.bak$/))));
	let out = [];
	for (let f in files) {
		let st = fs.stat(bdir + '/' + f);
		push(out, {
			name: f,
			size: st ? st.size : 0,
			mtime: st ? st.mtime : 0
		});
	}
	return out;
}

function restore_backup(kind, name, target_path) {
	if (!match(name, /^[0-9a-f_]+\.bak$/)) return { ok: false, error: 'Invalid backup name' };
	let src = BACKUP_DIR + '/' + kind + '/' + name;
	if (!fs.stat(src)) return { ok: false, error: 'Backup not found' };
	make_backup(kind, target_path);
	let res = run_cmd('cp -p ' + shell_quote(src) + ' ' + shell_quote(target_path));
	return { ok: res.code == 0, error: res.output };
}

// --- Service Status ---

function get_service_status() {
	let pid_res = run_cmd('pidof nfqws2');
	let pids = filter(split(trim(pid_res.output), /[ \t\r\n]+/), (x) => match(x, /^[0-9]+$/));
	let running = length(pids) > 0;
	let pid = running ? pids[0] : null;
	let ram_kb = 0;
	let uptime_sec = 0;

	if (running) {
		for (let p in pids) {
			let st = fs.readfile('/proc/' + p + '/status');
			if (st) {
				let m = match(st, /VmRSS:[ \t]+([0-9]+)[ \t]+kB/);
				if (m) ram_kb += int(m[1]);
			}
		}
		let pst = fs.stat('/proc/' + pid);
		if (pst) {
			uptime_sec = time() - pst.mtime;
			if (uptime_sec < 0) uptime_sec = 0;
		}
	}

	let cfg_raw = fs.readfile(Z2_CONFIG) || '';
	let enabled = false;
	for (let line in split(cfg_raw, /\r?\n/)) {
		let m = match(line, /^[ \t]*NFQWS2_ENABLE[ \t]*=[ \t]*['"]?([01])['"]?/);
		if (m) {
			enabled = (m[1] == '1');
			break;
		}
	}

	return {
		running: running,
		enabled: enabled,
		pids: pids,
		ram_kb: ram_kb,
		uptime_sec: uptime_sec
	};
}

// --- Config Parsing & Writing (POSIX ERE safe) ---

function extract_nfqws2_opt(raw) {
	let lines = split(raw, /\r?\n/);
	let in_opt = false;
	let quote_ch = '';
	let buf = [];

	for (let line in lines) {
		if (!in_opt) {
			let m = match(line, /^[ \t]*NFQWS2_OPT[ \t]*=[ \t]*(["'])(.*)$/);
			if (m) {
				quote_ch = m[1];
				let rest = m[2];
				let end_idx = index(rest, quote_ch);
				if (end_idx >= 0) {
					return { found: true, value: substr(rest, 0, end_idx) };
				}
				in_opt = true;
				if (length(rest) > 0) push(buf, rest);
			}
		} else {
			let end_idx = index(line, quote_ch);
			if (end_idx >= 0) {
				let before = substr(line, 0, end_idx);
				if (length(before) > 0) push(buf, before);
				return { found: true, value: join('\n', buf) };
			}
			push(buf, line);
		}
	}
	return { found: false, value: '' };
}

function replace_nfqws2_opt(raw, new_opt_block) {
	let lines = split(raw, /\r?\n/);
	let out = [];
	let in_opt = false;
	let quote_ch = '';
	let replaced = false;

	for (let line in lines) {
		if (!in_opt) {
			let m = match(line, /^[ \t]*NFQWS2_OPT[ \t]*=[ \t]*(["'])(.*)$/);
			if (m) {
				quote_ch = m[1];
				let rest = m[2];
				if (index(rest, quote_ch) >= 0) {
					push(out, new_opt_block);
					replaced = true;
				} else {
					in_opt = true;
				}
			} else {
				push(out, line);
			}
		} else {
			if (index(line, quote_ch) >= 0) {
				in_opt = false;
				push(out, new_opt_block);
				replaced = true;
			}
		}
	}
	if (!replaced) push(out, new_opt_block);
	return join('\n', out);
}

function tokenize_args(str) {
	let tokens = [];
	let cur = '';
	let in_q = '';
	let n = length(str);
	for (let i = 0; i < n; i++) {
		let ch = substr(str, i, 1);
		if (in_q != '') {
			cur += ch;
			if (ch == in_q) in_q = '';
		} else if (ch == '"' || ch == "'") {
			in_q = ch;
			cur += ch;
		} else if (ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n') {
			if (length(cur) > 0) {
				push(tokens, cur);
				cur = '';
			}
		} else {
			cur += ch;
		}
	}
	if (length(cur) > 0) push(tokens, cur);
	return tokens;
}

function split_opt_blocks(opt_val) {
	let tokens = tokenize_args(opt_val);
	let global_blobs = [];
	let blocks = [];
	let cur = [];
	let in_preamble = true;

	for (let tok in tokens) {
		if (tok == '--new') {
			in_preamble = false;
			if (length(cur) > 0) {
				push(blocks, { enabled: true, raw: join(' ', cur) });
				cur = [];
			}
			continue;
		}
		if (in_preamble && substr(tok, 0, 7) == '--blob=') {
			push(global_blobs, tok);
			continue;
		}
		in_preamble = false;
		push(cur, tok);
	}
	if (length(cur) > 0) {
		push(blocks, { enabled: true, raw: join(' ', cur) });
	}
	return { global_blobs: join('\n', global_blobs), blocks: blocks };
}

function parse_z2_config() {
	let raw = fs.readfile(Z2_CONFIG) || '';
	let vars = {};
	let keys_list = [
		'NFQWS2_ENABLE', 'INIT_APPLY_FW', 'MODE_FILTER',
		'NFQWS2_PORTS_TCP', 'NFQWS2_PORTS_UDP',
		'NFQWS2_TCP_PKT_OUT', 'NFQWS2_TCP_PKT_IN',
		'NFQWS2_UDP_PKT_OUT', 'NFQWS2_UDP_PKT_IN',
		'AUTOHOSTLIST_RETRANS_THRESHOLD', 'AUTOHOSTLIST_FAIL_THRESHOLD',
		'AUTOHOSTLIST_FAIL_TIME', 'AUTOHOSTLIST_DEBUGLOG'
	];

	for (let k in keys_list) {
		vars[k] = '';
	}
	for (let line in split(raw, /\r?\n/)) {
		for (let k in keys_list) {
			let re = regexp('^[ \\t]*' + k + '[ \\t]*=[ \\t]*[\'"]?([^\r\n\'"]*)[\'"]?');
			let m = match(line, re);
			if (m) vars[k] = trim(m[1]);
		}
	}

	let opt = extract_nfqws2_opt(raw);
	let parsed_opt = split_opt_blocks(opt.value);
	let blocks = parsed_opt.blocks;

	let disabled = [];
	let d_raw = fs.readfile(DISABLED_BLOCKS_FILE);
	if (d_raw) {
		try { disabled = json(d_raw); } catch (e) { disabled = []; }
	}

	let fakes = sort(filter(fs.lsdir(Z2_FAKE_DIR) || [], (n) => n != '.' && n != '..'));
	let ipsets = sort(filter(fs.lsdir(Z2_IPSET_DIR) || [], (n) => match(n, /\.txt$/)));

	return {
		raw: raw,
		vars: vars,
		global_blobs: parsed_opt.global_blobs,
		blocks: blocks,
		disabled_blocks: disabled,
		fakes: fakes,
		ipsets: ipsets,
		backups: list_backups('config')
	};
}

function update_z2_config_structured(payload) {
	let raw = fs.readfile(Z2_CONFIG) || '';
	make_backup('config', Z2_CONFIG);

	let vars = payload.vars || {};
	let lines = split(raw, /\r?\n/);
	for (let k in keys(vars)) {
		if (!match(k, /^[A-Z0-9_]+$/)) continue;
		let v = replace('' + vars[k], /["\r\n]/g, '');
		let re = regexp('^[ \\t]*' + k + '[ \\t]*=');
		let found = false;
		for (let i = 0; i < length(lines); i++) {
			if (match(lines[i], re)) {
				lines[i] = k + '=' + v;
				found = true;
				break;
			}
		}
		if (!found) push(lines, k + '=' + v);
	}
	raw = join('\n', lines);

	if (payload.blocks != null) {
		let active = [];
		let disabled = [];
		for (let b in payload.blocks) {
			let txt = trim('' + (b.raw || ''));
			if (!txt) continue;
			if (b.enabled === false) {
				push(disabled, { enabled: false, raw: txt, label: b.label || '' });
			} else {
				push(active, txt);
			}
		}
		fs.writefile(DISABLED_BLOCKS_FILE, sprintf('%J\n', disabled));

		let gblobs = trim('' + (payload.global_blobs || ''));
		let opt_parts = [];
		if (length(gblobs) > 0) push(opt_parts, gblobs);
		if (length(active) > 0) push(opt_parts, join('\n--new\n', active));
		let opt_block = 'NFQWS2_OPT="\n' + join('\n', opt_parts) + '\n"';
		raw = replace_nfqws2_opt(raw, opt_block);
	}

	fs.writefile(Z2_CONFIG, raw);
}

// --- v2rayA RoutingA / Xray Intersection ---

function get_v2raya_proxy_domains() {
	let domains = {};
	let found_source = '';
	let candidates = [
		'/etc/v2raya/config.json',
		'/var/run/v2raya/config.json',
		'/tmp/v2raya/config.json'
	];

	let ps_res = run_cmd('ps w | grep xray | grep -v grep');
	let cm = match(ps_res.output, /-c[ \t]+([^ \t\r\n]+)/);
	if (cm && !(cm[1] in candidates)) unshift(candidates, cm[1]);

	let cfg = null;
	for (let c in candidates) {
		let r = fs.readfile(c);
		if (r) {
			try {
				cfg = json(r);
				found_source = c;
				break;
			} catch (e) {}
		}
	}

	if (cfg && cfg.routing && cfg.routing.rules) {
		for (let rule in cfg.routing.rules) {
			let tag = rule.outboundTag || '';
			if (tag == 'direct' || tag == 'block' || tag == '') continue;
			if (rule.domain) {
				for (let d in rule.domain) {
					let clean = replace(d, /^(domain:|full:|keyword:|regexp:)/, '');
					clean = lc(trim(clean));
					if (clean && !match(clean, /^geosite:/)) {
						domains[clean] = tag;
					}
				}
			}
		}
	}

	return { source: found_source, domains: domains };
}

function check_v2raya_match(domain, v2_map) {
	let d = lc(trim(domain));
	if (!d || length(keys(v2_map)) == 0) return null;
	if (v2_map[d]) return v2_map[d];
	let parts = split(d, '.');
	for (let i = 1; i < length(parts) - 1; i++) {
		let parent = join('.', slice(parts, i));
		if (v2_map[parent]) return v2_map[parent];
	}
	return null;
}

// --- Domain & IP List Managers ---

function normalize_domain(line) {
	let s = trim(line);
	if (!s || substr(s, 0, 1) == '#') return s;
	s = replace(s, /^https?:\/\//i, '');
	s = replace(s, /\/.*$/, '');
	s = replace(s, /:[0-9]+$/, '');
	s = replace(s, /[ \t\r\n]+/g, '');
	s = lc(s);
	return s;
}

function get_list_data(kind) {
	let path = LIST_FILES[kind];
	if (!path) return null;
	let raw = fs.readfile(path) || '';
	let lines = split(raw, /\r?\n/);
	let v2 = (kind == 'hosts_user') ? get_v2raya_proxy_domains() : { source: '', domains: {} };

	let items = [];
	for (let i = 0; i < length(lines); i++) {
		let l = lines[i];
		if (i == length(lines) - 1 && l == '') continue;
		let is_comment = (trim(l) == '' || substr(trim(l), 0, 1) == '#');
		let conflict = (!is_comment && kind == 'hosts_user') ? check_v2raya_match(l, v2.domains) : null;
		push(items, {
			text: l,
			comment: is_comment,
			v2raya: conflict
		});
	}

	return {
		items: items,
		v2raya_source: v2.source,
		v2raya_count: length(keys(v2.domains)),
		backups: list_backups(kind)
	};
}

function save_list_data(kind, lines_arr) {
	let path = LIST_FILES[kind];
	if (!path) return { ok: false, error: 'Unknown list' };
	make_backup(kind, path);

	let seen = {};
	let out = [];
	let is_domain = (kind == 'hosts_user' || kind == 'hosts_exclude');

	for (let raw_l in lines_arr) {
		let l = '' + raw_l;
		let t = trim(l);
		if (t == '') continue;
		if (substr(t, 0, 1) == '#') {
			push(out, l);
			continue;
		}
		let norm = is_domain ? normalize_domain(t) : replace(t, /[ \t\r\n]+/g, '');
		if (!norm) continue;
		if (seen[norm]) continue;
		seen[norm] = true;
		push(out, norm);
	}

	fs.writefile(path, join('\n', out) + '\n');
	return { ok: true, count: length(out) };
}

// --- ipset-all.txt Stats, Lookup & Update ---

function get_ipset_all_stats() {
	let path = LIST_FILES.ipset_all;
	let st = fs.stat(path);
	let count = 0;
	if (st) {
		let res = run_cmd('grep -vcE "^(#|$)" ' + shell_quote(path));
		count = int(trim(res.output) || 0);
	}
	let cron_res = run_cmd('grep -F ' + shell_quote(CRON_MARKER) + ' ' + shell_quote(CRON_FILE) + ' 2>/dev/null');
	let cron_enabled = (cron_res.code == 0 && length(trim(cron_res.output)) > 0);
	let settings = load_settings();

	return {
		exists: !!st,
		size: st ? st.size : 0,
		mtime: st ? st.mtime : 0,
		count: count,
		url: settings.ipset_url,
		cron_enabled: cron_enabled,
		backups: list_backups('ipset_all')
	};
}

function check_ip_in_ipset(target) {
	let path = LIST_FILES.ipset_all;
	if (!fs.stat(path)) return { ok: false, error: 'ipset-all.txt not found' };

	let ips = [];
	let clean = normalize_domain(target);
	if (match(clean, /^([0-9]{1,3}\.){3}[0-9]{1,3}$/)) {
		push(ips, clean);
	} else {
		let ns = run_cmd('nslookup ' + shell_quote(clean));
		for (let line in split(ns.output, /\n/)) {
			let m = match(line, /^Address([ \t]+[0-9]+)?:[ \t]+([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+)/);
			if (m) push(ips, m[2]);
		}
	}

	if (length(ips) == 0) {
		return { ok: true, target: clean, ips: [], matches: [] };
	}

	let ip_list = join(',', ips);
	let awk_cmd = 'awk -v ips=' + shell_quote(ip_list) + ' \'' +
		'function ip2int(ip,   a,n) { split(ip,a,"."); return ((a[1]*256+a[2])*256+a[3])*256+a[4]; } ' +
		'BEGIN { n=split(ips, q, ","); for(i=1;i<=n;i++) qi[i]=ip2int(q[i]); } ' +
		'/^#/ || /^$/ { next } ' +
		'{ split($0, p, "/"); net=ip2int(p[1]); mask=(p[2]!="")?int(p[2]):32; ' +
		'  pow=2^(32-mask); net_base=int(net/pow)*pow; ' +
		'  for(i=1;i<=n;i++) { if (qi[i] >= net_base && qi[i] < net_base + pow) print q[i] " -> " $0; } ' +
		'}\' ' + shell_quote(path);

	let res = run_cmd(awk_cmd);
	let matches = filter(split(trim(res.output), /\n/), (x) => length(x) > 0);
	return {
		ok: true,
		target: clean,
		ips: ips,
		matches: matches
	};
}

function update_ipset_all() {
	let settings = load_settings();
	let url = settings.ipset_url || DEFAULT_IPSET_URL;
	let tmp = '/tmp/zapret2-web/ipset-all.dl';
	let used_proxy = false;

	let res = run_cmd('curl -fsSL --connect-timeout 10 --max-time 60 -o ' + shell_quote(tmp) + ' ' + shell_quote(url));
	if (res.code != 0 && settings.v2raya_proxy) {
		used_proxy = true;
		res = run_cmd('curl -fsSL --connect-timeout 10 --max-time 60 -x ' + shell_quote(settings.v2raya_proxy) + ' -o ' + shell_quote(tmp) + ' ' + shell_quote(url));
	}

	if (res.code != 0) {
		fs.unlink(tmp);
		return { ok: false, error: 'Download failed: ' + res.output };
	}

	let st = fs.stat(tmp);
	if (!st || st.size < 500) {
		fs.unlink(tmp);
		return { ok: false, error: 'Downloaded file is too small or empty' };
	}

	let check = run_cmd('grep -cE "^[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}" ' + shell_quote(tmp));
	let valid_lines = int(trim(check.output) || 0);
	if (valid_lines < 50) {
		fs.unlink(tmp);
		return { ok: false, error: 'Invalid ipset content (valid IPv4 lines: ' + valid_lines + ')' };
	}

	make_backup('ipset_all', LIST_FILES.ipset_all);
	let mv = run_cmd('mv -f ' + shell_quote(tmp) + ' ' + shell_quote(LIST_FILES.ipset_all));
	if (mv.code != 0) {
		return { ok: false, error: 'Failed to replace file: ' + mv.output };
	}

	return { ok: true, count: valid_lines, used_proxy: used_proxy };
}

function toggle_ipset_cron(enable) {
	let raw = fs.readfile(CRON_FILE) || '';
	let lines = filter(split(raw, /\r?\n/), (l) => index(l, CRON_MARKER) < 0 && l != '');
	if (enable) {
		push(lines, '0 4 * * 0 ' + APP_DIR + '/cgi-bin/cron-ipset.sh ' + CRON_MARKER);
	}
	fs.writefile(CRON_FILE, join('\n', lines) + '\n');
	run_cmd('/etc/init.d/cron restart');
	return { ok: true, cron_enabled: !!enable };
}

// --- Diagnostics & Logs ---

function diag_domain(domain) {
	let d = normalize_domain(domain);
	if (!d || !match(d, /^[a-z0-9.-]+$/)) {
		return { ok: false, error: 'Invalid domain' };
	}

	let ns_res = run_cmd('nslookup ' + shell_quote(d));
	let curl_res = run_cmd('curl -I -sS -o /dev/null --connect-timeout 5 --max-time 10 -w "HTTP_CODE=%{http_code}\\nREMOTE_IP=%{remote_ip}\\nTIME_DNS=%{time_namelookup}\\nTIME_CONNECT=%{time_connect}\\nTIME_TLS=%{time_appconnect}\\nTIME_TOTAL=%{time_total}\\n" ' + shell_quote('https://' + d + '/'));

	let in_hosts = run_cmd('grep -Fxi ' + shell_quote(d) + ' ' + shell_quote(LIST_FILES.hosts_user)).code == 0;
	let in_exclude = run_cmd('grep -Fxi ' + shell_quote(d) + ' ' + shell_quote(LIST_FILES.hosts_exclude)).code == 0;
	let v2 = get_v2raya_proxy_domains();
	let v2_tag = check_v2raya_match(d, v2.domains);
	let ip_check = check_ip_in_ipset(d);

	return {
		ok: true,
		domain: d,
		nslookup: ns_res.output,
		curl_code: curl_res.code,
		curl_output: curl_res.output,
		lists: {
			hosts_user: in_hosts,
			hosts_exclude: in_exclude,
			v2raya_tag: v2_tag,
			ipset_matches: ip_check.matches || []
		}
	};
}

// --- Main Router ---

ensure_dirs();
let method = getenv('REQUEST_METHOD') || 'GET';
let qs = parse_query(getenv('QUERY_STRING') || '');
let action = qs.action || 'status';

if (action == 'auth_status') {
	let auth = load_auth();
	send_json(200, {
		initialized: !!auth,
		authenticated: check_session()
	});
}

if (action == 'setup_password' && method == 'POST') {
	if (load_auth()) send_json(403, { error: 'Already initialized' });
	let body = read_body_json();
	if (!body || !body.password || length(body.password) < 4) {
		send_json(400, { error: 'Password must be at least 4 characters' });
	}
	set_password(body.password);
	let sid = create_session();
	send_json(200, { ok: true }, ['Set-Cookie: z2w_sid=' + sid + '; Path=/; HttpOnly; SameSite=Strict']);
}

if (action == 'login' && method == 'POST') {
	let body = read_body_json();
	if (!body || !body.password) send_json(400, { error: 'Missing password' });

	let fails = int(fs.readfile(FAIL_FILE) || 0);
	if (fails >= 5) {
		let st = fs.stat(FAIL_FILE);
		if (st && (time() - st.mtime) < 60) {
			send_json(429, { error: 'Too many attempts. Wait 60 seconds.' });
		}
		fails = 0;
	}

	if (!verify_password(body.password)) {
		fs.writefile(FAIL_FILE, '' + (fails + 1));
		send_json(401, { error: 'Invalid password' });
	}
	fs.unlink(FAIL_FILE);
	let sid = create_session();
	send_json(200, { ok: true }, ['Set-Cookie: z2w_sid=' + sid + '; Path=/; HttpOnly; SameSite=Strict']);
}

if (action == 'logout') {
	let sid = get_cookie('z2w_sid');
	if (sid && match(sid, /^[0-9a-f]{32,64}$/)) fs.unlink(SESSION_DIR + '/' + sid);
	send_json(200, { ok: true }, ['Set-Cookie: z2w_sid=; Path=/; Max-Age=0; HttpOnly; SameSite=Strict']);
}

if (!check_session()) {
	send_json(401, { error: 'Unauthorized' });
}

if (action == 'status') {
	send_json(200, get_service_status());
}

if (action == 'service' && method == 'POST') {
	let body = read_body_json();
	let op = body ? body.op : '';
	if (!(op in ['start', 'stop', 'restart'])) send_json(400, { error: 'Invalid operation' });
	let res = run_cmd(Z2_INIT + ' ' + op);
	send_json(200, {
		ok: res.code == 0,
		output: res.output,
		status: get_service_status()
	});
}

if (action == 'config_get') {
	send_json(200, parse_z2_config());
}

if (action == 'config_save' && method == 'POST') {
	let body = read_body_json();
	if (!body) send_json(400, { error: 'Invalid JSON' });
	if (body.raw != null) {
		make_backup('config', Z2_CONFIG);
		fs.writefile(Z2_CONFIG, '' + body.raw);
	} else {
		update_z2_config_structured(body);
	}
	let svc = null;
	if (body.restart) {
		let r = run_cmd(Z2_INIT + ' restart');
		svc = { ok: r.code == 0, output: r.output, status: get_service_status() };
	}
	send_json(200, { ok: true, service: svc, config: parse_z2_config() });
}

if (action == 'config_restore' && method == 'POST') {
	let body = read_body_json();
	let res = restore_backup('config', body.name || '', Z2_CONFIG);
	send_json(res.ok ? 200 : 400, { ok: res.ok, error: res.error, config: parse_z2_config() });
}

if (action == 'list_get') {
	let data = get_list_data(qs.kind || 'hosts_user');
	if (!data) send_json(400, { error: 'Unknown list' });
	send_json(200, data);
}

if (action == 'list_save' && method == 'POST') {
	let body = read_body_json();
	if (!body || !body.kind || !body.lines) send_json(400, { error: 'Invalid payload' });
	let res = save_list_data(body.kind, body.lines);
	if (!res.ok) send_json(400, res);
	let svc = null;
	if (body.restart) {
		let r = run_cmd(Z2_INIT + ' restart');
		svc = { ok: r.code == 0, output: r.output, status: get_service_status() };
	}
	send_json(200, { ok: true, count: res.count, service: svc, list: get_list_data(body.kind) });
}

if (action == 'list_restore' && method == 'POST') {
	let body = read_body_json();
	let kind = body ? body.kind : '';
	let path = LIST_FILES[kind];
	if (!path) send_json(400, { error: 'Unknown list' });
	let res = restore_backup(kind, body.name || '', path);
	send_json(res.ok ? 200 : 400, { ok: res.ok, error: res.error, list: get_list_data(kind) });
}

if (action == 'ipset_stats') {
	send_json(200, get_ipset_all_stats());
}

if (action == 'ipset_check') {
	send_json(200, check_ip_in_ipset(qs.target || ''));
}

if (action == 'ipset_update' && method == 'POST') {
	let res = update_ipset_all();
	send_json(res.ok ? 200 : 500, { ok: res.ok, error: res.error, count: res.count, used_proxy: res.used_proxy, stats: get_ipset_all_stats() });
}

if (action == 'ipset_cron' && method == 'POST') {
	let body = read_body_json();
	send_json(200, toggle_ipset_cron(body && body.enable));
}

if (action == 'ipset_restore' && method == 'POST') {
	let body = read_body_json();
	let res = restore_backup('ipset_all', body.name || '', LIST_FILES.ipset_all);
	send_json(res.ok ? 200 : 400, { ok: res.ok, error: res.error, stats: get_ipset_all_stats() });
}

if (action == 'diag') {
	send_json(200, diag_domain(qs.domain || ''));
}

if (action == 'logs') {
	let log_res = run_cmd('logread | grep -iE "zapret|nfqws" | tail -n 120');
	let init_res = run_cmd(Z2_INIT + ' status');
	send_json(200, {
		logread: log_res.output,
		init_status: init_res.output
	});
}

if (action == 'settings_get') {
	send_json(200, load_settings());
}

if (action == 'settings_save' && method == 'POST') {
	let body = read_body_json();
	if (!body) send_json(400, { error: 'Invalid JSON' });
	let s = load_settings();
	if (body.ipset_url) s.ipset_url = trim('' + body.ipset_url);
	if (body.v2raya_proxy != null) s.v2raya_proxy = trim('' + body.v2raya_proxy);
	if (body.max_backups) s.max_backups = int(body.max_backups);
	save_settings(s);
	send_json(200, { ok: true, settings: s });
}

if (action == 'change_password' && method == 'POST') {
	let body = read_body_json();
	if (!body || !body.old_password || !body.new_password) {
		send_json(400, { error: 'Missing password fields' });
	}
	if (!verify_password(body.old_password)) {
		send_json(403, { error: 'Current password is incorrect' });
	}
	if (length(body.new_password) < 4) {
		send_json(400, { error: 'New password must be at least 4 characters' });
	}
	set_password(body.new_password);
	send_json(200, { ok: true });
}

send_json(404, { error: 'Unknown action' });
EOF_Z2W_API
chmod 755 "$CGI_DIR/api"

cat << 'EOF_Z2W_CRON' > "$APP_DIR/cgi-bin/cron-ipset.sh"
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
EOF_Z2W_CRON
chmod 755 "$APP_DIR/cgi-bin/cron-ipset.sh"

cat << 'EOF_Z2W_HTML' > "$WWW_DIR/index.html"
<!DOCTYPE html>
<html lang="ru" data-theme="dark">
<head>
	<meta charset="UTF-8">
	<meta name="viewport" content="width=device-width, initial-scale=1.0">
	<title>Zapret2 Web</title>
	<link rel="stylesheet" href="style.css">
</head>
<body>
	<!-- Auth Screen -->
	<div id="auth-screen" class="auth-wrap hidden">
		<div class="auth-card">
			<div class="auth-logo">
				<span class="logo-badge">Z2</span>
				<div>
					<h1>Zapret2 Web</h1>
					<p class="muted" data-i18n="auth_sub">nfqws2 Control Panel</p>
				</div>
			</div>
			<div id="auth-setup-note" class="alert alert-info hidden" data-i18n="auth_setup_note">
				Первый запуск: задайте пароль для доступа к панели управления.
			</div>
			<form id="auth-form">
				<label class="field">
					<span data-i18n="password">Пароль</span>
					<input type="password" id="auth-password" autocomplete="current-password" required minlength="4">
				</label>
				<label class="field hidden" id="auth-confirm-wrap">
					<span data-i18n="password_confirm">Подтверждение пароля</span>
					<input type="password" id="auth-password-confirm" autocomplete="new-password">
				</label>
				<div id="auth-error" class="alert alert-danger hidden"></div>
				<button type="submit" class="btn btn-primary btn-block" id="auth-submit" data-i18n="login_btn">Войти</button>
			</form>
			<div class="auth-footer">
				<button type="button" class="btn btn-ghost btn-sm" id="auth-lang-btn">RU / EN</button>
				<button type="button" class="btn btn-ghost btn-sm" id="auth-theme-btn">☀ / ☾</button>
			</div>
		</div>
	</div>

	<!-- Main App -->
	<div id="app" class="hidden">
		<header class="topbar">
			<div class="topbar-left">
				<span class="logo-badge">Z2</span>
				<div class="brand">
					<span class="brand-title">Zapret2</span>
					<span id="status-pill" class="pill pill-off">
						<span class="dot"></span>
						<span id="status-text">...</span>
					</span>
				</div>
				<div class="status-meta" id="status-meta"></div>
			</div>
			<div class="topbar-actions">
				<button class="btn btn-success btn-sm" onclick="svcAction('start')" data-i18n="btn_start">Старт</button>
				<button class="btn btn-danger btn-sm" onclick="svcAction('stop')" data-i18n="btn_stop">Стоп</button>
				<button class="btn btn-warning btn-sm" onclick="svcAction('restart')" data-i18n="btn_restart">Перезапуск</button>
				<span class="divider"></span>
				<button class="btn btn-ghost btn-sm" id="debug-export-btn" onclick="openDebugExport()" title="Export Debug Markdown">Debug MD</button>
				<button class="btn btn-ghost btn-sm" id="lang-toggle" title="Language">RU</button>
				<button class="btn btn-ghost btn-sm" id="theme-toggle" title="Theme">☾</button>
				<button class="btn btn-ghost btn-sm" onclick="logout()" data-i18n="btn_logout">Выход</button>
			</div>
		</header>

		<nav class="tabs">
			<button class="tab active" data-tab="strategy" data-i18n="tab_strategy">Стратегии</button>
			<button class="tab" data-tab="domains" data-i18n="tab_domains">Домены</button>
			<button class="tab" data-tab="ipset" data-i18n="tab_ipset">IP-списки</button>
			<button class="tab" data-tab="diag" data-i18n="tab_diag">Диагностика и логи</button>
			<button class="tab" data-tab="settings" data-i18n="tab_settings">Настройки</button>
		</nav>

		<main class="container">
			<div id="toast-box" class="toast-box"></div>

			<!-- TAB: STRATEGY -->
			<section id="tab-strategy" class="tab-pane active">
				<div class="toolbar">
					<div class="btn-group">
						<button class="btn btn-sm active" id="mode-visual-btn" onclick="setConfigMode('visual')" data-i18n="mode_visual">Конструктор (--new)</button>
						<button class="btn btn-sm" id="mode-raw-btn" onclick="setConfigMode('raw')" data-i18n="mode_raw">Raw-конфиг</button>
					</div>
					<div class="toolbar-right">
						<select id="config-backup-select" class="input-sm"></select>
						<button class="btn btn-sm" onclick="restoreConfigBackup()" data-i18n="btn_restore">Откатить</button>
						<button class="btn btn-sm" onclick="saveConfig(false)" data-i18n="btn_save">Сохранить</button>
						<button class="btn btn-primary btn-sm" onclick="saveConfig(true)" data-i18n="btn_save_restart">Сохранить и перезапустить</button>
					</div>
				</div>

				<div id="config-visual-pane">
					<div class="card">
						<div class="card-header">
							<h3 data-i18n="cfg_main_params">Основные параметры (/opt/zapret2/config)</h3>
						</div>
						<div class="grid-3">
							<label class="field">
								<span>NFQWS2_ENABLE</span>
								<select id="cfg-NFQWS2_ENABLE">
									<option value="1">1 (Enabled)</option>
									<option value="0">0 (Disabled)</option>
								</select>
							</label>
							<label class="field">
								<span>INIT_APPLY_FW</span>
								<select id="cfg-INIT_APPLY_FW">
									<option value="1">1</option>
									<option value="0">0</option>
								</select>
							</label>
							<label class="field">
								<span>MODE_FILTER</span>
								<select id="cfg-MODE_FILTER">
									<option value="hostlist">hostlist</option>
									<option value="autohostlist">autohostlist</option>
									<option value="ipset">ipset</option>
									<option value="none">none</option>
								</select>
							</label>
							<label class="field">
								<span>NFQWS2_PORTS_TCP</span>
								<input type="text" id="cfg-NFQWS2_PORTS_TCP" placeholder="80,443">
							</label>
							<label class="field">
								<span>NFQWS2_PORTS_UDP</span>
								<input type="text" id="cfg-NFQWS2_PORTS_UDP" placeholder="443,50000-50099">
							</label>
							<label class="field">
								<span>NFQWS2_TCP_PKT_OUT / IN</span>
								<div class="row-2">
									<input type="text" id="cfg-NFQWS2_TCP_PKT_OUT" placeholder="OUT (9)">
									<input type="text" id="cfg-NFQWS2_TCP_PKT_IN" placeholder="IN (3)">
								</div>
							</label>
							<label class="field">
								<span>NFQWS2_UDP_PKT_OUT / IN</span>
								<div class="row-2">
									<input type="text" id="cfg-NFQWS2_UDP_PKT_OUT" placeholder="OUT (9)">
									<input type="text" id="cfg-NFQWS2_UDP_PKT_IN" placeholder="IN (0)">
								</div>
							</label>
							<label class="field">
								<span>AUTOHOSTLIST_RETRANS / FAIL</span>
								<div class="row-2">
									<input type="text" id="cfg-AUTOHOSTLIST_RETRANS_THRESHOLD" placeholder="RETRANS">
									<input type="text" id="cfg-AUTOHOSTLIST_FAIL_THRESHOLD" placeholder="FAIL">
								</div>
							</label>
							<label class="field">
								<span>AUTOHOSTLIST_FAIL_TIME / DEBUGLOG</span>
								<div class="row-2">
									<input type="text" id="cfg-AUTOHOSTLIST_FAIL_TIME" placeholder="TIME">
									<input type="text" id="cfg-AUTOHOSTLIST_DEBUGLOG" placeholder="0/1">
								</div>
							</label>
						</div>
					</div>

					<div class="card mt-3">
						<div class="card-header row-between">
							<h3 data-i18n="cfg_blobs_title">Глобальные блобы (--blob=...)</h3>
							<div class="row-inline">
								<select id="global-fake-sel" class="input-sm"></select>
								<button class="btn btn-sm" type="button" onclick="insertGlobalFakeBlob()">+ Blob</button>
							</div>
						</div>
						<textarea id="cfg-global-blobs" class="code-area" rows="3" spellcheck="false" placeholder="--blob=tls_google:@/opt/zapret2/files/fake/tls_clienthello_www_google_com.bin"></textarea>
					</div>

					<div class="section-head">
						<h3 data-i18n="cfg_blocks_title">Блоки стратегий (NFQWS2_OPT / --new)</h3>
						<button class="btn btn-primary btn-sm" onclick="addStrategyBlock()" data-i18n="btn_add_block">+ Добавить блок --new</button>
					</div>
					<div id="blocks-list" class="blocks-list"></div>
				</div>

				<div id="config-raw-pane" class="hidden">
					<div class="card">
						<textarea id="cfg-raw-textarea" class="code-area" rows="24" spellcheck="false"></textarea>
					</div>
				</div>
			</section>

			<!-- TAB: DOMAINS -->
			<section id="tab-domains" class="tab-pane hidden">
				<div class="toolbar">
					<div class="btn-group">
						<button class="btn btn-sm active" id="list-hosts_user-btn" onclick="loadDomainList('hosts_user')">zapret-hosts-user.txt</button>
						<button class="btn btn-sm" id="list-hosts_exclude-btn" onclick="loadDomainList('hosts_exclude')">zapret-hosts-user-exclude.txt</button>
					</div>
					<div class="toolbar-right">
						<select id="domain-backup-select" class="input-sm"></select>
						<button class="btn btn-sm" onclick="restoreListBackup('domain')" data-i18n="btn_restore">Откатить</button>
						<button class="btn btn-sm" onclick="saveDomainList(false)" data-i18n="btn_save">Сохранить</button>
						<button class="btn btn-primary btn-sm" onclick="saveDomainList(true)" data-i18n="btn_save_restart">Сохранить и перезапустить</button>
					</div>
				</div>

				<div id="v2raya-banner" class="alert alert-info hidden"></div>

				<div class="grid-2-asym">
					<div class="card">
						<div class="card-header">
							<h3 data-i18n="dom_add_title">Добавить домены</h3>
						</div>
						<p class="muted small" data-i18n="dom_add_hint">Вставьте один или несколько доменов/URL (по одному на строку или через пробел/запятую). Протокол, путь и дубли удаляются автоматически.</p>
						<textarea id="domain-add-input" class="code-area" rows="5" placeholder="https://example.com/path&#10;youtube.com"></textarea>
						<div class="mt-2">
							<button class="btn btn-primary btn-sm" onclick="addDomainsFromInput()" data-i18n="btn_add">Добавить в список</button>
						</div>
					</div>

					<div class="card">
						<div class="card-header row-between">
							<h3><span data-i18n="dom_list_title">Список</span> (<span id="domain-count">0</span>)</h3>
							<input type="text" id="domain-search" class="input-sm" placeholder="Поиск..." oninput="renderDomainTable()">
						</div>
						<div id="domain-table-wrap" class="list-scroll"></div>
					</div>
				</div>
			</section>

			<!-- TAB: IPSET -->
			<section id="tab-ipset" class="tab-pane hidden">
				<div class="grid-2-asym">
					<!-- ipset-all.txt -->
					<div class="card">
						<div class="card-header row-between">
							<h3>ipset-all.txt</h3>
							<button class="btn btn-primary btn-sm" id="ipset-update-btn" onclick="updateIpsetAll()" data-i18n="btn_update_ipset">Обновить сейчас</button>
						</div>
						<div id="ipset-stats-box" class="stats-grid"></div>
						<div class="row-between mt-3">
							<label class="switch-row">
								<input type="checkbox" id="ipset-cron-toggle" onchange="toggleIpsetCron(this.checked)">
								<span data-i18n="ipset_cron_label">Автообновление по cron (раз в неделю, Вс 04:00)</span>
							</label>
						</div>
						<div class="row-between mt-3">
							<select id="ipset-backup-select" class="input-sm"></select>
							<button class="btn btn-sm" onclick="restoreIpsetBackup()" data-i18n="btn_restore">Откатить</button>
						</div>
						<hr class="sep">
						<h4 data-i18n="ipset_check_title">Проверка IP или домена в ipset-all.txt</h4>
						<div class="row-inline mt-2">
							<input type="text" id="ipset-check-input" placeholder="162.159.135.42 или discord.com">
							<button class="btn btn-sm btn-primary" onclick="checkIpInIpset()" data-i18n="btn_check">Проверить</button>
						</div>
						<div id="ipset-check-result" class="mt-2"></div>
					</div>

					<!-- zapret-ip-exclude.txt -->
					<div class="card">
						<div class="card-header row-between">
							<h3>zapret-ip-exclude.txt (<span id="ipex-count">0</span>)</h3>
							<div class="btn-group">
								<select id="ipex-backup-select" class="input-sm"></select>
								<button class="btn btn-sm" onclick="restoreListBackup('ipex')" data-i18n="btn_restore">Откатить</button>
								<button class="btn btn-primary btn-sm" onclick="saveIpExclude(true)" data-i18n="btn_save_restart">Сохранить и перезапустить</button>
							</div>
						</div>
						<div class="row-inline mt-2">
							<input type="text" id="ipex-add-input" placeholder="192.168.0.0/16, 10.0.0.0/8">
							<button class="btn btn-sm btn-primary" onclick="addIpExclude()" data-i18n="btn_add">Добавить</button>
							<input type="text" id="ipex-search" class="input-sm" placeholder="Поиск..." oninput="renderIpExclude()">
						</div>
						<div id="ipex-table-wrap" class="list-scroll mt-2"></div>
					</div>
				</div>
			</section>

			<!-- TAB: DIAGNOSTICS & LOGS -->
			<section id="tab-diag" class="tab-pane hidden">
				<div class="card">
					<div class="card-header">
						<h3 data-i18n="diag_title">Быстрая проверка домена с роутера (nslookup + curl)</h3>
					</div>
					<div class="row-inline">
						<input type="text" id="diag-domain-input" placeholder="youtube.com">
						<button class="btn btn-primary btn-sm" id="diag-run-btn" onclick="runDiag()" data-i18n="btn_check">Проверить</button>
					</div>
					<p class="muted small mt-2" data-i18n="diag_output_note">
						Примечание: curl выполняется с самого роутера (цепочка OUTPUT). Если v2rayA перехватывает локальный трафик или Zapret2 настроен только на LAN-форвардинг, результат может отличаться от клиентского устройства.
					</p>
					<div id="diag-result" class="mt-3 hidden"></div>
				</div>

				<div class="card mt-3">
					<div class="card-header row-between">
						<h3 data-i18n="logs_title">Системные логи (logread | zapret / nfqws)</h3>
						<button class="btn btn-sm" onclick="loadLogs()" data-i18n="btn_refresh">Обновить</button>
					</div>
					<div id="init-status-box" class="code-box small mb-2"></div>
					<pre id="logs-box" class="code-box"></pre>
				</div>
			</section>

			<!-- TAB: SETTINGS -->
			<section id="tab-settings" class="tab-pane hidden">
				<div class="grid-2-asym">
					<div class="card">
						<div class="card-header">
							<h3 data-i18n="set_general">Настройки обновлений и бэкапов</h3>
						</div>
						<label class="field">
							<span>URL ipset-all.txt</span>
							<input type="text" id="set-ipset-url">
						</label>
						<label class="field">
							<span data-i18n="set_proxy">Fallback-прокси v2rayA (curl -x)</span>
							<input type="text" id="set-v2raya-proxy" placeholder="socks5h://127.0.0.1:20170">
						</label>
						<label class="field">
							<span data-i18n="set_backups">Макс. число бэкапов</span>
							<input type="number" id="set-max-backups" min="1" max="10" value="3">
						</label>
						<button class="btn btn-primary btn-sm mt-2" onclick="saveSettings()" data-i18n="btn_save">Сохранить</button>
					</div>

					<div class="card">
						<div class="card-header">
							<h3 data-i18n="set_password">Смена пароля панели</h3>
						</div>
						<label class="field">
							<span data-i18n="old_password">Текущий пароль</span>
							<input type="password" id="pw-old">
						</label>
						<label class="field">
							<span data-i18n="new_password">Новый пароль</span>
							<input type="password" id="pw-new">
						</label>
						<button class="btn btn-warning btn-sm mt-2" onclick="changePassword()" data-i18n="btn_change_pw">Сменить пароль</button>
					</div>
				</div>
			</section>
		</main>
	</div>

	<div id="debug-modal" class="modal-backdrop hidden">
		<div class="modal-card">
			<div class="card-header row-between">
				<h3>Debug Export (Markdown)</h3>
				<div class="btn-group">
					<button class="btn btn-sm" onclick="copyDebugMd()">Copy</button>
					<button class="btn btn-primary btn-sm" onclick="downloadDebugMd()">Download .md</button>
					<button class="btn btn-sm btn-ghost" onclick="closeDebugExport()">✕</button>
				</div>
			</div>
			<textarea id="debug-md-text" class="code-area" rows="20" readonly></textarea>
		</div>
	</div>

	<script src="app.js"></script>
</body>
</html>
EOF_Z2W_HTML
chmod 644 "$WWW_DIR/index.html"

cat << 'EOF_Z2W_CSS' > "$WWW_DIR/style.css"
:root {
	--bg: #0f1117;
	--surface: #181b24;
	--surface-2: #202430;
	--border: #2c3142;
	--text: #e6e9f0;
	--muted: #8c95ab;
	--primary: #4f8cff;
	--primary-hover: #3b76e8;
	--success: #22c55e;
	--danger: #ef4444;
	--warning: #f59e0b;
	--info-bg: rgba(79, 140, 255, 0.12);
	--danger-bg: rgba(239, 68, 68, 0.14);
	--warn-bg: rgba(245, 158, 11, 0.14);
	--radius: 8px;
}

[data-theme="light"] {
	--bg: #f3f5f9;
	--surface: #ffffff;
	--surface-2: #f8fafc;
	--border: #dce1eb;
	--text: #1e293b;
	--muted: #64748b;
	--primary: #2563eb;
	--primary-hover: #1d4ed8;
	--info-bg: rgba(37, 99, 235, 0.08);
	--danger-bg: rgba(239, 68, 68, 0.09);
	--warn-bg: rgba(245, 158, 11, 0.12);
}

* { box-sizing: border-box; }
body {
	margin: 0;
	font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
	background: var(--bg);
	color: var(--text);
	font-size: 14px;
	line-height: 1.45;
}

.hidden { display: none !important; }
.muted { color: var(--muted); }
.small { font-size: 12px; }
.mt-2 { margin-top: 8px; }
.mt-3 { margin-top: 14px; }
.mb-2 { margin-bottom: 8px; }

/* Auth */
.auth-wrap {
	min-height: 100vh;
	display: flex;
	align-items: center;
	justify-content: center;
	padding: 16px;
}
.auth-card {
	width: 100%;
	max-width: 380px;
	background: var(--surface);
	border: 1px solid var(--border);
	border-radius: 12px;
	padding: 24px;
}
.auth-logo {
	display: flex;
	align-items: center;
	gap: 12px;
	margin-bottom: 18px;
}
.auth-logo h1 { margin: 0; font-size: 18px; }
.auth-logo p { margin: 0; font-size: 12px; }
.auth-footer {
	display: flex;
	justify-content: space-between;
	margin-top: 14px;
}

.logo-badge {
	display: inline-flex;
	align-items: center;
	justify-content: center;
	width: 34px;
	height: 34px;
	border-radius: 8px;
	background: var(--primary);
	color: #fff;
	font-weight: 700;
	font-size: 14px;
}

/* Topbar */
.topbar {
	display: flex;
	flex-wrap: wrap;
	align-items: center;
	justify-content: space-between;
	gap: 12px;
	padding: 10px 20px;
	background: var(--surface);
	border-bottom: 1px solid var(--border);
}
.topbar-left, .topbar-actions, .brand {
	display: flex;
	align-items: center;
	gap: 10px;
	flex-wrap: wrap;
}
.brand-title { font-weight: 700; font-size: 16px; }
.status-meta { font-size: 12px; color: var(--muted); }
.divider { width: 1px; height: 20px; background: var(--border); margin: 0 2px; }

.pill {
	display: inline-flex;
	align-items: center;
	gap: 6px;
	padding: 3px 10px;
	border-radius: 999px;
	font-size: 12px;
	font-weight: 600;
}
.pill .dot { width: 8px; height: 8px; border-radius: 50%; }
.pill-on { background: rgba(34, 197, 94, 0.16); color: var(--success); }
.pill-on .dot { background: var(--success); }
.pill-off { background: var(--danger-bg); color: var(--danger); }
.pill-off .dot { background: var(--danger); }

/* Tabs */
.tabs {
	display: flex;
	gap: 4px;
	padding: 0 20px;
	background: var(--surface);
	border-bottom: 1px solid var(--border);
	overflow-x: auto;
}
.tab {
	background: none;
	border: none;
	color: var(--muted);
	padding: 11px 14px;
	cursor: pointer;
	font-weight: 500;
	border-bottom: 2px solid transparent;
	white-space: nowrap;
}
.tab:hover { color: var(--text); }
.tab.active { color: var(--primary); border-bottom-color: var(--primary); }

/* Layout */
.container { max-width: 1240px; margin: 0 auto; padding: 18px 20px; }
.card {
	background: var(--surface);
	border: 1px solid var(--border);
	border-radius: var(--radius);
	padding: 16px;
}
.card-header { margin-bottom: 12px; }
.card-header h3 { margin: 0; font-size: 15px; }
.section-head {
	display: flex;
	align-items: center;
	justify-content: space-between;
	margin: 18px 0 10px;
}
.section-head h3 { margin: 0; font-size: 15px; }

.toolbar {
	display: flex;
	flex-wrap: wrap;
	align-items: center;
	justify-content: space-between;
	gap: 10px;
	margin-bottom: 14px;
}
.toolbar-right, .btn-group { display: flex; align-items: center; gap: 6px; flex-wrap: wrap; }

.grid-3 { display: grid; grid-template-columns: repeat(auto-fit, minmax(230px, 1fr)); gap: 12px; }
.grid-2-asym { display: grid; grid-template-columns: 1fr 1.2fr; gap: 16px; }
@media (max-width: 860px) { .grid-2-asym { grid-template-columns: 1fr; } }

.row-2 { display: grid; grid-template-columns: 1fr 1fr; gap: 6px; }
.row-between { display: flex; align-items: center; justify-content: space-between; gap: 8px; flex-wrap: wrap; }
.row-inline { display: flex; align-items: center; gap: 8px; }
.row-inline input[type="text"] { flex: 1; }

/* Inputs & Buttons */
.field { display: flex; flex-direction: column; gap: 5px; margin-bottom: 10px; }
.field > span { font-size: 12px; color: var(--muted); font-weight: 500; }

input[type="text"], input[type="password"], input[type="number"], select, textarea {
	background: var(--surface-2);
	color: var(--text);
	border: 1px solid var(--border);
	border-radius: 6px;
	padding: 7px 10px;
	font-size: 13px;
	width: 100%;
	outline: none;
}
input:focus, select:focus, textarea:focus { border-color: var(--primary); }
.input-sm { padding: 5px 8px; font-size: 12px; width: auto; min-width: 120px; }

.code-area, .code-box {
	font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
	font-size: 12px;
	background: var(--surface-2);
	border: 1px solid var(--border);
	border-radius: 6px;
	padding: 10px;
	color: var(--text);
}
.code-box { white-space: pre-wrap; word-break: break-all; max-height: 420px; overflow: auto; margin: 0; }

.btn {
	border: 1px solid var(--border);
	background: var(--surface-2);
	color: var(--text);
	padding: 7px 13px;
	border-radius: 6px;
	cursor: pointer;
	font-size: 13px;
	font-weight: 500;
}
.btn:hover { filter: brightness(1.1); }
.btn:disabled { opacity: 0.5; cursor: not-allowed; }
.btn-sm { padding: 5px 10px; font-size: 12px; }
.btn-block { width: 100%; }
.btn-primary, .btn.active { background: var(--primary); border-color: var(--primary); color: #fff; }
.btn-success { background: var(--success); border-color: var(--success); color: #fff; }
.btn-danger { background: var(--danger); border-color: var(--danger); color: #fff; }
.btn-warning { background: var(--warning); border-color: var(--warning); color: #111; }
.btn-ghost { background: transparent; border-color: transparent; }

/* Strategy Blocks */
.blocks-list { display: flex; flex-direction: column; gap: 12px; }
.block-card {
	background: var(--surface);
	border: 1px solid var(--border);
	border-left: 4px solid var(--primary);
	border-radius: var(--radius);
	padding: 14px;
}
.block-card.disabled { opacity: 0.65; border-left-color: var(--muted); }
.block-head {
	display: flex;
	align-items: center;
	justify-content: space-between;
	gap: 8px;
	margin-bottom: 10px;
	flex-wrap: wrap;
}
.block-title { font-weight: 600; display: flex; align-items: center; gap: 8px; }
.badge {
	display: inline-block;
	padding: 2px 7px;
	border-radius: 4px;
	font-size: 11px;
	font-weight: 600;
	background: var(--surface-2);
	border: 1px solid var(--border);
}
.badge-warn { background: var(--warn-bg); color: var(--warning); border-color: rgba(245,158,11,0.35); }
.badge-ok { background: rgba(34,197,94,0.14); color: var(--success); border-color: rgba(34,197,94,0.35); }

/* Lists */
.list-scroll { max-height: 440px; overflow-y: auto; border: 1px solid var(--border); border-radius: 6px; }
.list-row {
	display: flex;
	align-items: center;
	justify-content: space-between;
	gap: 8px;
	padding: 6px 10px;
	border-bottom: 1px solid var(--border);
	font-family: ui-monospace, monospace;
	font-size: 12px;
}
.list-row:last-child { border-bottom: none; }
.list-row.is-comment { color: var(--muted); font-style: italic; background: var(--surface-2); }
.list-row-left { display: flex; align-items: center; gap: 8px; min-width: 0; word-break: break-all; }

.stats-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; }
.stat-box { background: var(--surface-2); border: 1px solid var(--border); border-radius: 6px; padding: 10px; }
.stat-val { font-size: 16px; font-weight: 700; }
.stat-lbl { font-size: 11px; color: var(--muted); }

.switch-row { display: flex; align-items: center; gap: 8px; cursor: pointer; font-size: 13px; }
.switch-row input { width: auto; }
.sep { border: none; border-top: 1px solid var(--border); margin: 14px 0; }

.alert { padding: 9px 12px; border-radius: 6px; font-size: 13px; margin-bottom: 12px; }
.alert-info { background: var(--info-bg); border: 1px solid rgba(79,140,255,0.3); }
.alert-danger { background: var(--danger-bg); border: 1px solid rgba(239,68,68,0.35); color: var(--danger); }

.toast-box { position: fixed; bottom: 18px; right: 18px; z-index: 999; display: flex; flex-direction: column; gap: 8px; }
.toast {
	background: var(--surface);
	border: 1px solid var(--border);
	border-left: 4px solid var(--primary);
	padding: 10px 14px;
	border-radius: 6px;
	box-shadow: 0 6px 20px rgba(0,0,0,0.35);
	font-size: 13px;
}
.toast.ok { border-left-color: var(--success); }
.toast.err { border-left-color: var(--danger); }

.modal-backdrop {
	position: fixed;
	inset: 0;
	background: rgba(0, 0, 0, 0.65);
	display: flex;
	align-items: center;
	justify-content: center;
	padding: 16px;
	z-index: 1000;
}
.modal-card {
	width: 100%;
	max-width: 820px;
	background: var(--surface);
	border: 1px solid var(--border);
	border-radius: 10px;
	padding: 16px;
}
EOF_Z2W_CSS
chmod 644 "$WWW_DIR/style.css"

cat << 'EOF_Z2W_JS' > "$WWW_DIR/app.js"
'use strict';

const I18N = {
	ru: {
		auth_sub: 'Панель управления nfqws2',
		auth_setup_note: 'Первый запуск: задайте пароль для доступа к панели управления.',
		password: 'Пароль',
		password_confirm: 'Подтверждение пароля',
		login_btn: 'Войти',
		setup_btn: 'Создать пароль и войти',
		btn_start: 'Старт',
		btn_stop: 'Стоп',
		btn_restart: 'Перезапуск',
		btn_logout: 'Выход',
		tab_strategy: 'Стратегии',
		tab_domains: 'Домены',
		tab_ipset: 'IP-списки',
		tab_diag: 'Диагностика и логи',
		tab_settings: 'Настройки',
		mode_visual: 'Конструктор (--new)',
		mode_raw: 'Raw-конфиг',
		btn_restore: 'Откатить',
		btn_save: 'Сохранить',
		btn_save_restart: 'Сохранить и перезапустить',
		cfg_main_params: 'Основные параметры (/opt/zapret2/config)',
		cfg_blobs_title: 'Глобальные блобы (--blob=...)',
		cfg_blocks_title: 'Блоки стратегий (NFQWS2_OPT / --new)',
		btn_add_block: '+ Добавить блок --new',
		dom_add_title: 'Добавить домены',
		dom_add_hint: 'Вставьте один или несколько доменов/URL. Протокол, путь и дубли удаляются автоматически.',
		btn_add: 'Добавить',
		dom_list_title: 'Список',
		btn_update_ipset: 'Обновить сейчас',
		ipset_cron_label: 'Автообновление по cron (раз в неделю, Вс 04:00)',
		ipset_check_title: 'Проверка IP или домена в ipset-all.txt',
		btn_check: 'Проверить',
		diag_title: 'Быстрая проверка домена с роутера (nslookup + curl)',
		diag_output_note: 'Примечание: curl выполняется с самого роутера (OUTPUT). При перехвате локального трафика v2rayA или работе Zapret2 только на FORWARD результат может отличаться от клиента.',
		logs_title: 'Системные логи (logread | zapret / nfqws)',
		btn_refresh: 'Обновить',
		set_general: 'Настройки обновлений и бэкапов',
		set_proxy: 'Fallback-прокси v2rayA (curl -x)',
		set_backups: 'Макс. число бэкапов',
		set_password: 'Смена пароля панели',
		old_password: 'Текущий пароль',
		new_password: 'Новый пароль',
		btn_change_pw: 'Сменить пароль',
		running: 'Работает',
		stopped: 'Остановлен',
		saved_ok: 'Сохранено',
		restored_ok: 'Восстановлено из бэкапа',
		v2raya_warn: 'Обнаружены правила v2rayA (RoutingA/Xray) для %d доменов. Подсвеченные домены уходят в VPN раньше Zapret2.',
		block_proto: 'Фильтр портов/протокола',
		block_target: 'Цель фильтрации',
		block_target_val: 'Значение цели',
		block_fake: 'Вставить фейк-блоб',
		block_args: 'Аргументы стратегии (--lua-desync и др.)',
		target_hostlist: '<HOSTLIST> (общий список)',
		target_domains: '--hostlist-domains= (домены)',
		target_hostlist_file: '--hostlist= (файл)',
		target_ipset: '--ipset= (файл IP)',
		target_none: 'Без фильтра цели (весь трафик порта)',
		entries: 'Записей',
		size: 'Размер',
		updated: 'Обновлён'
	},
	en: {
		auth_sub: 'nfqws2 Control Panel',
		auth_setup_note: 'First run: set a password to protect this panel.',
		password: 'Password',
		password_confirm: 'Confirm Password',
		login_btn: 'Sign In',
		setup_btn: 'Set Password & Sign In',
		btn_start: 'Start',
		btn_stop: 'Stop',
		btn_restart: 'Restart',
		btn_logout: 'Logout',
		tab_strategy: 'Strategies',
		tab_domains: 'Domains',
		tab_ipset: 'IP Lists',
		tab_diag: 'Diagnostics & Logs',
		tab_settings: 'Settings',
		mode_visual: 'Builder (--new)',
		mode_raw: 'Raw Config',
		btn_restore: 'Rollback',
		btn_save: 'Save',
		btn_save_restart: 'Save & Restart',
		cfg_main_params: 'Core Parameters (/opt/zapret2/config)',
		cfg_blobs_title: 'Global Blobs (--blob=...)',
		cfg_blocks_title: 'Strategy Blocks (NFQWS2_OPT / --new)',
		btn_add_block: '+ Add --new Block',
		dom_add_title: 'Add Domains',
		dom_add_hint: 'Paste one or more domains/URLs. Protocol, paths and duplicates are stripped automatically.',
		btn_add: 'Add',
		dom_list_title: 'List',
		btn_update_ipset: 'Update Now',
		ipset_cron_label: 'Auto-update via cron (weekly, Sun 04:00)',
		ipset_check_title: 'Check IP or domain against ipset-all.txt',
		btn_check: 'Check',
		diag_title: 'Quick Domain Check from Router (nslookup + curl)',
		diag_output_note: 'Note: curl runs from router OUTPUT chain. If v2rayA intercepts local traffic or Zapret2 only handles FORWARD, results may differ from LAN clients.',
		logs_title: 'System Logs (logread | zapret / nfqws)',
		btn_refresh: 'Refresh',
		set_general: 'Update & Backup Settings',
		set_proxy: 'v2rayA Fallback Proxy (curl -x)',
		set_backups: 'Max Backups',
		set_password: 'Change Panel Password',
		old_password: 'Current Password',
		new_password: 'New Password',
		btn_change_pw: 'Change Password',
		running: 'Running',
		stopped: 'Stopped',
		saved_ok: 'Saved',
		restored_ok: 'Restored from backup',
		v2raya_warn: 'Detected v2rayA proxy rules for %d domains. Highlighted domains route to VPN before Zapret2.',
		block_proto: 'Port/Protocol Filter',
		block_target: 'Target Filter',
		block_target_val: 'Target Value',
		block_fake: 'Insert Fake Blob',
		block_args: 'Strategy Arguments (--lua-desync, etc.)',
		target_hostlist: '<HOSTLIST> (global list)',
		target_domains: '--hostlist-domains= (inline domains)',
		target_hostlist_file: '--hostlist= (file)',
		target_ipset: '--ipset= (IP file)',
		target_none: 'No target filter (all port traffic)',
		entries: 'Entries',
		size: 'Size',
		updated: 'Updated'
	}
};

let state = {
	lang: localStorage.getItem('z2w_lang') || 'ru',
	theme: localStorage.getItem('z2w_theme') || 'dark',
	initialized: true,
	configMode: 'visual',
	configData: null,
	blocks: [],
	domainKind: 'hosts_user',
	domainItems: [],
	ipExcludeItems: [],
	lastErrors: []
};

function t(k) { return (I18N[state.lang] && I18N[state.lang][k]) || k; }

function applyTheme() {
	document.documentElement.setAttribute('data-theme', state.theme);
	const btn = document.getElementById('theme-toggle');
	if (btn) btn.textContent = state.theme === 'dark' ? '☀' : '☾';
}

function applyLang() {
	document.querySelectorAll('[data-i18n]').forEach(el => {
		const k = el.getAttribute('data-i18n');
		if (I18N[state.lang][k]) el.textContent = I18N[state.lang][k];
	});
	const btn = document.getElementById('lang-toggle');
	if (btn) btn.textContent = state.lang.toUpperCase();
}

function toast(msg, type = 'ok') {
	const box = document.getElementById('toast-box');
	const el = document.createElement('div');
	el.className = 'toast ' + type;
	el.textContent = msg;
	box.appendChild(el);
	setTimeout(() => el.remove(), 3500);
}

async function api(action, opts = {}) {
	let url = '/cgi-bin/api?action=' + encodeURIComponent(action);
	if (opts.params) {
		for (const [k, v] of Object.entries(opts.params)) {
			url += '&' + encodeURIComponent(k) + '=' + encodeURIComponent(v);
		}
	}
	const res = await fetch(url, {
		method: opts.body ? 'POST' : 'GET',
		headers: opts.body ? { 'Content-Type': 'application/json' } : {},
		body: opts.body ? JSON.stringify(opts.body) : undefined
	});
	const data = await res.json().catch(() => ({}));
	if (res.status === 401 && action !== 'login' && action !== 'auth_status') {
		showAuthScreen(true);
		throw new Error('Unauthorized');
	}
	if (!res.ok) {
		const msg = data.error || ('HTTP ' + res.status);
		state.lastErrors.push(`[${new Date().toLocaleTimeString()}] ${action}: ${msg}`);
		if (state.lastErrors.length > 20) state.lastErrors.shift();
		throw new Error(msg);
	}
	return data;
}

// --- Auth ---

function showAuthScreen(initialized) {
	state.initialized = initialized;
	document.getElementById('app').classList.add('hidden');
	document.getElementById('auth-screen').classList.remove('hidden');
	document.getElementById('auth-setup-note').classList.toggle('hidden', initialized);
	document.getElementById('auth-confirm-wrap').classList.toggle('hidden', initialized);
	document.getElementById('auth-submit').textContent = initialized ? t('login_btn') : t('setup_btn');
}

document.getElementById('auth-form').addEventListener('submit', async (e) => {
	e.preventDefault();
	const errEl = document.getElementById('auth-error');
	errEl.classList.add('hidden');
	const pw = document.getElementById('auth-password').value;
	try {
		if (!state.initialized) {
			const pw2 = document.getElementById('auth-password-confirm').value;
			if (pw !== pw2) throw new Error(state.lang === 'ru' ? 'Пароли не совпадают' : 'Passwords do not match');
			await api('setup_password', { body: { password: pw } });
		} else {
			await api('login', { body: { password: pw } });
		}
		document.getElementById('auth-password').value = '';
		await bootApp();
	} catch (err) {
		errEl.textContent = err.message;
		errEl.classList.remove('hidden');
	}
});

async function logout() {
	await api('logout');
	showAuthScreen(true);
}

// --- Service Status ---

function renderStatus(st) {
	const pill = document.getElementById('status-pill');
	const txt = document.getElementById('status-text');
	const meta = document.getElementById('status-meta');
	pill.className = 'pill ' + (st.running ? 'pill-on' : 'pill-off');
	txt.textContent = st.running ? t('running') : t('stopped');
	if (st.running) {
		const mb = (st.ram_kb / 1024).toFixed(1);
		const hrs = Math.floor(st.uptime_sec / 3600);
		const mins = Math.floor((st.uptime_sec % 3600) / 60);
		meta.textContent = `PID: ${st.pids.join(',')} | RAM: ${mb} MB | Up: ${hrs}h ${mins}m`;
	} else {
		meta.textContent = '';
	}
}

async function refreshStatus() {
	try {
		const st = await api('status');
		renderStatus(st);
	} catch (e) {}
}

async function svcAction(op) {
	try {
		const res = await api('service', { body: { op } });
		renderStatus(res.status);
		toast(op.toUpperCase() + ': ' + (res.ok ? 'OK' : res.output), res.ok ? 'ok' : 'err');
	} catch (e) {
		toast(e.message, 'err');
	}
}

// --- Strategy Block Parser / Serializer ---

function tokenizeBlockArgs(str) {
	const tokens = [];
	let cur = '';
	let inQ = '';
	for (let i = 0; i < str.length; i++) {
		const ch = str[i];
		if (inQ) {
			cur += ch;
			if (ch === inQ) inQ = '';
		} else if (ch === '"' || ch === "'") {
			inQ = ch;
			cur += ch;
		} else if (/\s/.test(ch)) {
			if (cur.length) { tokens.push(cur); cur = ''; }
		} else {
			cur += ch;
		}
	}
	if (cur.length) tokens.push(cur);
	return tokens;
}

function parseOptBlock(raw, enabled = true) {
	const tokens = tokenizeBlockArgs(raw);
	const protos = [];
	let targetType = 'none';
	let targetVal = '';
	let macroName = '<HOSTLIST>';
	const rest = [];

	for (const tok of tokens) {
		if (/^--filter-(tcp|udp|l7|ssid)=/.test(tok)) {
			protos.push(tok);
		} else if (tok === '<HOSTLIST>' || tok === '<HOSTLIST_NOAUTO>') {
			targetType = 'hostlist_macro';
			macroName = tok;
		} else if (tok.startsWith('--hostlist-domains=')) {
			targetType = 'domains';
			targetVal = tok.slice('--hostlist-domains='.length);
		} else if (tok.startsWith('--hostlist=')) {
			targetType = 'hostlist_file';
			targetVal = tok.slice('--hostlist='.length);
		} else if (tok.startsWith('--ipset=')) {
			targetType = 'ipset';
			targetVal = tok.slice('--ipset='.length);
		} else {
			rest.push(tok);
		}
	}
	return { enabled, proto: protos.join(' '), targetType, targetVal, macroName, args: rest.join('\n') };
}

function serializeOptBlock(b) {
	const parts = [];
	if (b.proto.trim()) parts.push(b.proto.trim());
	if (b.targetType === 'hostlist_macro') parts.push(b.macroName || '<HOSTLIST>');
	else if (b.targetType === 'domains' && b.targetVal.trim()) parts.push('--hostlist-domains=' + b.targetVal.trim());
	else if (b.targetType === 'hostlist_file' && b.targetVal.trim()) parts.push('--hostlist=' + b.targetVal.trim());
	else if (b.targetType === 'ipset' && b.targetVal.trim()) parts.push('--ipset=' + b.targetVal.trim());
	if (b.args.trim()) parts.push(b.args.trim());
	return parts.join('\n');
}

function renderBlocks() {
	const wrap = document.getElementById('blocks-list');
	wrap.innerHTML = '';
	const fakes = (state.configData && state.configData.fakes) || [];
	const ipsets = (state.configData && state.configData.ipsets) || [];

	state.blocks.forEach((b, idx) => {
		const card = document.createElement('div');
		card.className = 'block-card' + (b.enabled ? '' : ' disabled');

		const fakeOptions = fakes.map(f => `<option value="/opt/zapret2/files/fake/${f}">${f}</option>`).join('');
		const ipsetHint = ipsets.map(f => `/opt/zapret2/ipset/${f}`).join(', ');

		card.innerHTML = `
			<div class="block-head">
				<div class="block-title">
					<input type="checkbox" ${b.enabled ? 'checked' : ''} onchange="toggleBlock(${idx}, this.checked)">
					<span>#${idx + 1}</span>
					<span class="badge">${escHtml(b.proto || 'all')}</span>
					<span class="badge">${escHtml(b.targetType)}</span>
				</div>
				<div class="btn-group">
					<button class="btn btn-sm" onclick="moveBlock(${idx}, -1)" ${idx === 0 ? 'disabled' : ''}>↑</button>
					<button class="btn btn-sm" onclick="moveBlock(${idx}, 1)" ${idx === state.blocks.length - 1 ? 'disabled' : ''}>↓</button>
					<button class="btn btn-sm" onclick="cloneBlock(${idx})">⧉</button>
					<button class="btn btn-sm btn-danger" onclick="removeBlock(${idx})">✕</button>
				</div>
			</div>
			<div class="grid-3">
				<label class="field">
					<span>${t('block_proto')}</span>
					<input type="text" value="${escAttr(b.proto)}" placeholder="--filter-tcp=443" oninput="state.blocks[${idx}].proto=this.value">
				</label>
				<label class="field">
					<span>${t('block_target')}</span>
					<select onchange="state.blocks[${idx}].targetType=this.value; renderBlocks();">
						<option value="hostlist_macro" ${b.targetType==='hostlist_macro'?'selected':''}>${t('target_hostlist')}</option>
						<option value="domains" ${b.targetType==='domains'?'selected':''}>${t('target_domains')}</option>
						<option value="hostlist_file" ${b.targetType==='hostlist_file'?'selected':''}>${t('target_hostlist_file')}</option>
						<option value="ipset" ${b.targetType==='ipset'?'selected':''}>${t('target_ipset')}</option>
						<option value="none" ${b.targetType==='none'?'selected':''}>${t('target_none')}</option>
					</select>
				</label>
				<label class="field ${b.targetType === 'hostlist_macro' || b.targetType === 'none' ? 'hidden' : ''}">
					<span>${t('block_target_val')}</span>
					<input type="text" value="${escAttr(b.targetVal)}" placeholder="${b.targetType==='domains'?'discord.com,youtube.com':'/opt/zapret2/ipset/...'}" title="${escAttr(ipsetHint)}" oninput="state.blocks[${idx}].targetVal=this.value">
				</label>
			</div>
			<div class="row-inline mb-2">
				<select id="fake-sel-${idx}" class="input-sm">
					<option value="">-- ${t('block_fake')} --</option>
					${fakeOptions}
				</select>
				<button class="btn btn-sm" type="button" onclick="insertFakeBlob(${idx})">+ Blob</button>
			</div>
			<label class="field">
				<span>${t('block_args')}</span>
				<textarea id="block-args-${idx}" class="code-area" rows="4" spellcheck="false" oninput="state.blocks[${idx}].args=this.value">${escHtml(b.args)}</textarea>
			</label>
		`;
		wrap.appendChild(card);
	});
}

function toggleBlock(i, v) { state.blocks[i].enabled = v; renderBlocks(); }
function moveBlock(i, dir) {
	const j = i + dir;
	if (j < 0 || j >= state.blocks.length) return;
	[state.blocks[i], state.blocks[j]] = [state.blocks[j], state.blocks[i]];
	renderBlocks();
}
function cloneBlock(i) { state.blocks.splice(i + 1, 0, { ...state.blocks[i] }); renderBlocks(); }
function removeBlock(i) { state.blocks.splice(i, 1); renderBlocks(); }
function addStrategyBlock() {
	state.blocks.push({ enabled: true, proto: '--filter-tcp=443', targetType: 'hostlist_macro', targetVal: '', args: '--lua-desync=multisplit:pos=1,midsld' });
	renderBlocks();
}
function insertFakeBlob(idx) {
	const sel = document.getElementById('fake-sel-' + idx);
	if (!sel || !sel.value) return;
	const ta = document.getElementById('block-args-' + idx);
	const fname = sel.value.split('/').pop().replace(/\.bin$/, '').replace(/[^a-zA-Z0-9_]/g, '_');
	const snippet = `--blob=${fname}:@${sel.value}`;
	ta.value = (ta.value ? ta.value + '\n' : '') + snippet;
	state.blocks[idx].args = ta.value;
}

function insertGlobalFakeBlob() {
	const sel = document.getElementById('global-fake-sel');
	if (!sel || !sel.value) return;
	const ta = document.getElementById('cfg-global-blobs');
	const fname = sel.value.split('/').pop().replace(/\.bin$/, '').replace(/[^a-zA-Z0-9_]/g, '_');
	const snippet = `--blob=${fname}:@${sel.value}`;
	ta.value = (ta.value ? ta.value + '\n' : '') + snippet;
}

async function loadConfig() {
	const data = await api('config_get');
	state.configData = data;
	document.getElementById('cfg-raw-textarea').value = data.raw || '';
	document.getElementById('cfg-global-blobs').value = data.global_blobs || '';

	const gSel = document.getElementById('global-fake-sel');
	if (gSel) {
		const fakes = data.fakes || [];
		gSel.innerHTML = `<option value="">-- ${t('block_fake')} --</option>` +
			fakes.map(f => `<option value="/opt/zapret2/files/fake/${escAttr(f)}">${escHtml(f)}</option>`).join('');
	}

	Object.keys(data.vars || {}).forEach(k => {
		const el = document.getElementById('cfg-' + k);
		if (el) el.value = data.vars[k];
	});

	state.blocks = (data.blocks || []).map(b => parseOptBlock(b.raw, true))
		.concat((data.disabled_blocks || []).map(b => parseOptBlock(b.raw, false)));
	renderBlocks();
	fillBackupSelect('config-backup-select', data.backups);
}

function setConfigMode(mode) {
	state.configMode = mode;
	document.getElementById('mode-visual-btn').classList.toggle('active', mode === 'visual');
	document.getElementById('mode-raw-btn').classList.toggle('active', mode === 'raw');
	document.getElementById('config-visual-pane').classList.toggle('hidden', mode !== 'visual');
	document.getElementById('config-raw-pane').classList.toggle('hidden', mode !== 'raw');
}

async function saveConfig(restart) {
	try {
		let payload = { restart };
		if (state.configMode === 'raw') {
			payload.raw = document.getElementById('cfg-raw-textarea').value;
		} else {
			const vars = {};
			document.querySelectorAll('[id^="cfg-"]').forEach(el => {
				if (el.id === 'cfg-raw-textarea' || el.id === 'cfg-global-blobs') return;
				const k = el.id.replace('cfg-', '');
				vars[k] = el.value;
			});
			payload.vars = vars;
			payload.global_blobs = document.getElementById('cfg-global-blobs').value;
			payload.blocks = state.blocks.map(b => ({ enabled: b.enabled, raw: serializeOptBlock(b) }));
		}
		const res = await api('config_save', { body: payload });
		if (res.service) renderStatus(res.service.status);
		toast(t('saved_ok'));
		await loadConfig();
	} catch (e) {
		toast(e.message, 'err');
	}
}

async function restoreConfigBackup() {
	const name = document.getElementById('config-backup-select').value;
	if (!name) return;
	try {
		await api('config_restore', { body: { name } });
		toast(t('restored_ok'));
		await loadConfig();
	} catch (e) {
		toast(e.message, 'err');
	}
}

// --- Domains ---

async function loadDomainList(kind) {
	state.domainKind = kind;
	document.getElementById('list-hosts_user-btn').classList.toggle('active', kind === 'hosts_user');
	document.getElementById('list-hosts_exclude-btn').classList.toggle('active', kind === 'hosts_exclude');

	const data = await api('list_get', { params: { kind } });
	state.domainItems = data.items || [];
	fillBackupSelect('domain-backup-select', data.backups);

	const banner = document.getElementById('v2raya-banner');
	if (kind === 'hosts_user' && data.v2raya_count > 0) {
		banner.textContent = t('v2raya_warn').replace('%d', data.v2raya_count) + ` (${data.v2raya_source})`;
		banner.classList.remove('hidden');
	} else {
		banner.classList.add('hidden');
	}
	renderDomainTable();
}

function renderDomainTable() {
	const q = (document.getElementById('domain-search').value || '').trim().toLowerCase();
	const wrap = document.getElementById('domain-table-wrap');
	const activeCount = state.domainItems.filter(x => !x.comment).length;
	document.getElementById('domain-count').textContent = activeCount;

	wrap.innerHTML = '';
	state.domainItems.forEach((item, idx) => {
		if (q && !item.text.toLowerCase().includes(q)) return;
		const row = document.createElement('div');
		row.className = 'list-row' + (item.comment ? ' is-comment' : '');
		const badge = item.v2raya ? `<span class="badge badge-warn">v2rayA: ${escHtml(item.v2raya)}</span>` : '';
		row.innerHTML = `
			<div class="list-row-left">
				<span>${escHtml(item.text)}</span>
				${badge}
			</div>
			<button class="btn btn-sm btn-ghost" onclick="removeDomainItem(${idx})">✕</button>
		`;
		wrap.appendChild(row);
	});
}

function cleanDomainInput(s) {
	return s.trim().replace(/^https?:\/\//i, '').replace(/\/.*$/, '').replace(/:\d+$/, '').toLowerCase();
}

function addDomainsFromInput() {
	const ta = document.getElementById('domain-add-input');
	const raw = ta.value.split(/[\s,;]+/).map(cleanDomainInput).filter(Boolean);
	if (!raw.length) return;
	const existing = new Set(state.domainItems.filter(x => !x.comment).map(x => x.text.toLowerCase()));
	let added = 0;
	for (const d of raw) {
		if (!existing.has(d)) {
			existing.add(d);
			state.domainItems.push({ text: d, comment: false, v2raya: null });
			added++;
		}
	}
	ta.value = '';
	renderDomainTable();
	toast(`+${added}`);
}

function removeDomainItem(idx) {
	state.domainItems.splice(idx, 1);
	renderDomainTable();
}

async function saveDomainList(restart) {
	try {
		const res = await api('list_save', {
			body: {
				kind: state.domainKind,
				lines: state.domainItems.map(x => x.text),
				restart
			}
		});
		if (res.service) renderStatus(res.service.status);
		toast(`${t('saved_ok')} (${res.count})`);
		await loadDomainList(state.domainKind);
	} catch (e) {
		toast(e.message, 'err');
	}
}

async function restoreListBackup(which) {
	const sel = document.getElementById(which === 'domain' ? 'domain-backup-select' : 'ipex-backup-select');
	const kind = which === 'domain' ? state.domainKind : 'ip_exclude';
	if (!sel || !sel.value) return;
	try {
		await api('list_restore', { body: { kind, name: sel.value } });
		toast(t('restored_ok'));
		if (which === 'domain') await loadDomainList(kind);
		else await loadIpExclude();
	} catch (e) {
		toast(e.message, 'err');
	}
}

// --- IP Lists ---

async function loadIpsetAllStats() {
	const st = await api('ipset_stats');
	const box = document.getElementById('ipset-stats-box');
	const kb = (st.size / 1024).toFixed(1);
	const dt = st.mtime ? new Date(st.mtime * 1000).toLocaleString() : '—';
	box.innerHTML = `
		<div class="stat-box"><div class="stat-val">${st.count}</div><div class="stat-lbl">${t('entries')}</div></div>
		<div class="stat-box"><div class="stat-val">${kb} KB</div><div class="stat-lbl">${t('size')}</div></div>
		<div class="stat-box"><div class="stat-val" style="font-size:12px">${dt}</div><div class="stat-lbl">${t('updated')}</div></div>
	`;
	document.getElementById('ipset-cron-toggle').checked = !!st.cron_enabled;
	fillBackupSelect('ipset-backup-select', st.backups);
}

async function updateIpsetAll() {
	const btn = document.getElementById('ipset-update-btn');
	btn.disabled = true;
	try {
		const res = await api('ipset_update', { body: {} });
		toast(`ipset-all.txt: ${res.count} (${res.used_proxy ? 'via proxy' : 'direct'})`);
		await loadIpsetAllStats();
	} catch (e) {
		toast(e.message, 'err');
	} finally {
		btn.disabled = false;
	}
}

async function toggleIpsetCron(enable) {
	try {
		await api('ipset_cron', { body: { enable } });
		toast(t('saved_ok'));
	} catch (e) {
		toast(e.message, 'err');
	}
}

async function restoreIpsetBackup() {
	const name = document.getElementById('ipset-backup-select').value;
	if (!name) return;
	try {
		await api('ipset_restore', { body: { name } });
		toast(t('restored_ok'));
		await loadIpsetAllStats();
	} catch (e) {
		toast(e.message, 'err');
	}
}

async function checkIpInIpset() {
	const target = document.getElementById('ipset-check-input').value.trim();
	if (!target) return;
	const box = document.getElementById('ipset-check-result');
	box.innerHTML = '<span class="muted">...</span>';
	try {
		const res = await api('ipset_check', { params: { target } });
		if (!res.ips.length) {
			box.innerHTML = `<div class="alert alert-danger">DNS failed / No IPv4 resolved</div>`;
			return;
		}
		if (res.matches.length) {
			box.innerHTML = `<div class="alert alert-info"><strong>Match:</strong><br>${res.matches.map(escHtml).join('<br>')}</div>`;
		} else {
			box.innerHTML = `<div class="alert">IPs (${res.ips.join(', ')}) — NOT in ipset-all.txt</div>`;
		}
	} catch (e) {
		box.innerHTML = `<div class="alert alert-danger">${escHtml(e.message)}</div>`;
	}
}

async function loadIpExclude() {
	const data = await api('list_get', { params: { kind: 'ip_exclude' } });
	state.ipExcludeItems = data.items || [];
	fillBackupSelect('ipex-backup-select', data.backups);
	renderIpExclude();
}

function renderIpExclude() {
	const q = (document.getElementById('ipex-search').value || '').trim().toLowerCase();
	const wrap = document.getElementById('ipex-table-wrap');
	document.getElementById('ipex-count').textContent = state.ipExcludeItems.filter(x => !x.comment).length;
	wrap.innerHTML = '';
	state.ipExcludeItems.forEach((item, idx) => {
		if (q && !item.text.toLowerCase().includes(q)) return;
		const row = document.createElement('div');
		row.className = 'list-row' + (item.comment ? ' is-comment' : '');
		row.innerHTML = `<span>${escHtml(item.text)}</span><button class="btn btn-sm btn-ghost" onclick="state.ipExcludeItems.splice(${idx},1);renderIpExclude();">✕</button>`;
		wrap.appendChild(row);
	});
}

function addIpExclude() {
	const inp = document.getElementById('ipex-add-input');
	const items = inp.value.split(/[\s,;]+/).map(x => x.trim()).filter(Boolean);
	const seen = new Set(state.ipExcludeItems.map(x => x.text));
	for (const ip of items) {
		if (!seen.has(ip)) {
			seen.add(ip);
			state.ipExcludeItems.push({ text: ip, comment: false });
		}
	}
	inp.value = '';
	renderIpExclude();
}

async function saveIpExclude(restart) {
	try {
		const res = await api('list_save', { body: { kind: 'ip_exclude', lines: state.ipExcludeItems.map(x => x.text), restart } });
		if (res.service) renderStatus(res.service.status);
		toast(`${t('saved_ok')} (${res.count})`);
		await loadIpExclude();
	} catch (e) {
		toast(e.message, 'err');
	}
}

// --- Diagnostics & Logs ---

async function runDiag() {
	const dom = document.getElementById('diag-domain-input').value.trim();
	if (!dom) return;
	const btn = document.getElementById('diag-run-btn');
	const out = document.getElementById('diag-result');
	btn.disabled = true;
	out.classList.remove('hidden');
	out.innerHTML = '<span class="muted">Running...</span>';
	try {
		const res = await api('diag', { params: { domain: dom } });
		const l = res.lists;
		const badges = [
			`<span class="badge ${l.hosts_user ? 'badge-ok' : ''}">hosts-user: ${l.hosts_user ? 'YES' : 'NO'}</span>`,
			`<span class="badge ${l.hosts_exclude ? 'badge-warn' : ''}">exclude: ${l.hosts_exclude ? 'YES' : 'NO'}</span>`,
			l.v2raya_tag ? `<span class="badge badge-warn">v2rayA: ${escHtml(l.v2raya_tag)}</span>` : `<span class="badge">v2rayA: direct</span>`,
			`<span class="badge ${l.ipset_matches.length ? 'badge-ok' : ''}">ipset-all: ${l.ipset_matches.length ? l.ipset_matches.join(', ') : 'NO'}</span>`
		].join(' ');
		out.innerHTML = `
			<div class="mb-2">${badges}</div>
			<div class="grid-2-asym">
				<div><strong>curl (code=${res.curl_code})</strong><pre class="code-box mt-2">${escHtml(res.curl_output)}</pre></div>
				<div><strong>nslookup</strong><pre class="code-box mt-2">${escHtml(res.nslookup)}</pre></div>
			</div>
		`;
	} catch (e) {
		out.innerHTML = `<div class="alert alert-danger">${escHtml(e.message)}</div>`;
	} finally {
		btn.disabled = false;
	}
}

async function loadLogs() {
	try {
		const res = await api('logs');
		document.getElementById('init-status-box').textContent = res.init_status || '';
		document.getElementById('logs-box').textContent = res.logread || '(empty)';
	} catch (e) {}
}

// --- Settings ---

async function loadSettings() {
	const s = await api('settings_get');
	document.getElementById('set-ipset-url').value = s.ipset_url || '';
	document.getElementById('set-v2raya-proxy').value = s.v2raya_proxy || '';
	document.getElementById('set-max-backups').value = s.max_backups || 3;
}

async function saveSettings() {
	try {
		await api('settings_save', {
			body: {
				ipset_url: document.getElementById('set-ipset-url').value,
				v2raya_proxy: document.getElementById('set-v2raya-proxy').value,
				max_backups: Number(document.getElementById('set-max-backups').value || 3)
			}
		});
		toast(t('saved_ok'));
	} catch (e) {
		toast(e.message, 'err');
	}
}

async function changePassword() {
	try {
		await api('change_password', {
			body: {
				old_password: document.getElementById('pw-old').value,
				new_password: document.getElementById('pw-new').value
			}
		});
		document.getElementById('pw-old').value = '';
		document.getElementById('pw-new').value = '';
		toast(t('saved_ok'));
	} catch (e) {
		toast(e.message, 'err');
	}
}

// --- Utils & Init ---

function fillBackupSelect(id, list) {
	const sel = document.getElementById(id);
	if (!sel) return;
	sel.innerHTML = (list || []).map(b => `<option value="${escAttr(b.name)}">${escHtml(b.name.replace('.bak', ''))}</option>`).join('') || '<option value="">—</option>';
}

function escHtml(s) {
	return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
}
function escAttr(s) {
	return escHtml(s).replace(/"/g, '&quot;');
}

document.querySelectorAll('.tab').forEach(btn => {
	btn.addEventListener('click', async () => {
		document.querySelectorAll('.tab').forEach(b => b.classList.remove('active'));
		document.querySelectorAll('.tab-pane').forEach(p => p.classList.add('hidden'));
		btn.classList.add('active');
		const tab = btn.getAttribute('data-tab');
		document.getElementById('tab-' + tab).classList.remove('hidden');
		try {
			if (tab === 'domains') await loadDomainList(state.domainKind);
			if (tab === 'ipset') { await loadIpsetAllStats(); await loadIpExclude(); }
			if (tab === 'diag') await loadLogs();
			if (tab === 'settings') await loadSettings();
		} catch (e) {
			toast(e.message, 'err');
		}
	});
});

function toggleLang() {
	state.lang = state.lang === 'ru' ? 'en' : 'ru';
	localStorage.setItem('z2w_lang', state.lang);
	applyLang();
	if (state.configData) renderBlocks();
}

function toggleTheme() {
	state.theme = state.theme === 'dark' ? 'light' : 'dark';
	localStorage.setItem('z2w_theme', state.theme);
	applyTheme();
}

document.getElementById('lang-toggle').addEventListener('click', toggleLang);
document.getElementById('auth-lang-btn').addEventListener('click', toggleLang);
document.getElementById('theme-toggle').addEventListener('click', toggleTheme);
document.getElementById('auth-theme-btn').addEventListener('click', toggleTheme);

function buildDebugMarkdown() {
	const activeTabBtn = document.querySelector('.tab.active');
	const activeTab = activeTabBtn ? activeTabBtn.getAttribute('data-tab') : 'unknown';
	const lines = [];
	lines.push('# Zapret2 Web Debug Snapshot');
	lines.push(`- Timestamp: ${new Date().toISOString()}`);
	lines.push(`- Active Tab: ${activeTab}`);
	lines.push(`- Config Mode: ${state.configMode}`);
	lines.push(`- Service Status: ${document.getElementById('status-text').textContent} (${document.getElementById('status-meta').textContent || 'n/a'})`);
	lines.push('');

	if (state.configData) {
		lines.push('## Config Variables');
		lines.push('```ini');
		Object.keys(state.configData.vars || {}).forEach(k => {
			lines.push(`${k}=${state.configData.vars[k]}`);
		});
		lines.push('```');
		lines.push('');

		lines.push('## Global Blobs (`--blob=...`)');
		lines.push('```text');
		lines.push(document.getElementById('cfg-global-blobs').value || '(empty)');
		lines.push('```');
		lines.push('');

		lines.push(`## Parsed Strategy Cards (${state.blocks.length} blocks)`);
		state.blocks.forEach((b, i) => {
			lines.push(`### Block #${i + 1} (${b.enabled ? 'ENABLED' : 'DISABLED'})`);
			lines.push(`- **proto**: \`${b.proto || '(empty)'}\``);
			lines.push(`- **targetType**: \`${b.targetType}\` | **targetVal**: \`${b.targetVal || '(empty)'}\``);
			lines.push('- **args**:');
			lines.push('```text');
			lines.push(b.args || '(empty)');
			lines.push('```');
		});
		lines.push('');

		lines.push('## Raw `/opt/zapret2/config`');
		lines.push('```sh');
		lines.push(state.configData.raw || '');
		lines.push('```');
		lines.push('');
	}

	if (state.domainItems && state.domainItems.length) {
		const v2Hits = state.domainItems.filter(x => x.v2raya).map(x => `${x.text} -> ${x.v2raya}`);
		lines.push(`## Loaded Domain List (${state.domainKind}): ${state.domainItems.length} lines`);
		if (v2Hits.length) {
			lines.push(`- v2rayA overlaps (${v2Hits.length}): ${v2Hits.slice(0, 30).join(', ')}`);
		}
		lines.push('');
	}

	if (state.lastErrors.length) {
		lines.push('## Recent API Errors');
		lines.push('```text');
		state.lastErrors.forEach(e => lines.push(e));
		lines.push('```');
		lines.push('');
	}

	const diagBox = document.getElementById('diag-result');
	if (diagBox && !diagBox.classList.contains('hidden')) {
		lines.push('## Last Diagnostics Output');
		lines.push('```text');
		lines.push(diagBox.innerText);
		lines.push('```');
	}

	return lines.join('\n');
}

function openDebugExport() {
	document.getElementById('debug-md-text').value = buildDebugMarkdown();
	document.getElementById('debug-modal').classList.remove('hidden');
}

function closeDebugExport() {
	document.getElementById('debug-modal').classList.add('hidden');
}

function copyDebugMd() {
	const ta = document.getElementById('debug-md-text');
	ta.select();
	try {
		if (navigator.clipboard && window.isSecureContext) {
			navigator.clipboard.writeText(ta.value);
		} else {
			document.execCommand('copy');
		}
		toast('Copied!');
	} catch (e) {
		toast('Copy failed, use Download .md', 'err');
	}
}

function downloadDebugMd() {
	const blob = new Blob([document.getElementById('debug-md-text').value], { type: 'text/markdown;charset=utf-8' });
	const a = document.createElement('a');
	a.href = URL.createObjectURL(blob);
	a.download = 'zapret2-debug.md';
	a.click();
	URL.revokeObjectURL(a.href);
}

async function bootApp() {
	document.getElementById('auth-screen').classList.add('hidden');
	document.getElementById('app').classList.remove('hidden');
	await refreshStatus();
	await loadConfig();
	setInterval(refreshStatus, 10000);
}

(async function init() {
	applyTheme();
	applyLang();
	try {
		const auth = await api('auth_status');
		if (!auth.authenticated) {
			showAuthScreen(auth.initialized);
		} else {
			await bootApp();
		}
	} catch (e) {
		showAuthScreen(true);
		const errEl = document.getElementById('auth-error');
		errEl.textContent = 'API Error: ' + e.message;
		errEl.classList.remove('hidden');
	}
})();
EOF_Z2W_JS
chmod 644 "$WWW_DIR/app.js"

if [ -f "$SYSUPGRADE_CONF" ]; then
	grep -qxF "/opt/zapret2-web" "$SYSUPGRADE_CONF" || echo "/opt/zapret2-web" >> "$SYSUPGRADE_CONF"
	grep -qxF "/etc/init.d/zapret2-web" "$SYSUPGRADE_CONF" || echo "/etc/init.d/zapret2-web" >> "$SYSUPGRADE_CONF"
fi

"$INIT_SCRIPT" enable
"$INIT_SCRIPT" restart

LAN_IP=$(ubus call network.interface.lan status 2>/dev/null | jsonfilter -e '@["ipv4-address"][0].address' 2>/dev/null || ip -4 -o addr show dev br-lan 2>/dev/null | awk '{split($4,a,"/"); print a[1]; exit}')
echo ""
echo "Zapret2 Web installed and started!"
echo "Open in browser: http://${LAN_IP:-192.168.1.1}:2018"
