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
