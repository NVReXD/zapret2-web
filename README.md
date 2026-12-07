# Zapret2 Web

Лёгкая, изолированная и современная веб-панель администрирования для **Zapret2 (`nfqws2`)** на роутерах под управлением **OpenWrt 24.10+** (протестировано на GL.iNet GL-MT6000 / Flint 2).

## Основные возможности

- **Изолированный запуск:** отдельный `procd`-инстанс `uhttpd` с динамической привязкой к IP-адресу LAN-интерфейса (`br-lan`, порт `2018`). Не затрагивает системный `nginx:80`, LuCI и системные Lua-пакеты.
- **Ноль тяжёлых зависимостей:** бэкенд на встроенном в OpenWrt `ucode` + `ash`, фронтенд — чистый HTML/CSS/JS без внешних CDN (работает полностью офлайн).
- **Безопасность:** отдельный пароль панели (задаётся при первом входе), солёный SHA-256, `HttpOnly; SameSite=Strict` cookie-сессии и защита от подбора пароля.
- **Управление службой:** живой статус `nfqws2` (PID, потребление RAM, uptime) и кнопки `Start` / `Stop` / `Restart`.
- **Конструктор стратегий (`/opt/zapret2/config`):**
  - Редактирование основных параметров (`NFQWS2_ENABLE`, `INIT_APPLY_FW`, `MODE_FILTER`, порты, `PKT_OUT/IN`, `AUTOHOSTLIST_*`).
  - Отдельный блок глобальных `--blob=...` с быстрой вставкой файлов из `/opt/zapret2/files/fake/`.
  - Визуальное разбиение `NFQWS2_OPT` на карточки по `--new` (включение/отключение блока, изменение порядка, клонирование, разбор `--filter-*`, цели и `--lua-desync`).
  - Вкладка **Raw-конфиг**, автоматические резервные копии перед каждым сохранением и откат в один клик.
- **Менеджер доменов (`zapret-hosts-user.txt`, `zapret-hosts-user-exclude.txt`):**
  - Сохранение комментариев `#`, автоочистка вставляемых URL (обрезка `http(s)://`, путей и портов), защита от дублей.
  - Автоматическая подсветка пересечений с правилами **v2rayA** (`RoutingA` / Xray `config.json`), чтобы видеть домены, уходящие в прокси раньше `nfqws2`.
- **Менеджер IP-списков (`ipset-all.txt`, `zapret-ip-exclude.txt`):**
  - Статистика по `ipset-all.txt` без загрузки десятков тысяч строк в браузер.
  - Быстрая проверка вхождения IPv4 или домена в `ipset-all.txt`.
  - Обновление `ipset-all.txt` по кнопке (с fallback через локальный прокси `v2rayA`) и опциональный еженедельный `cron`.
- **Диагностика и логи:** проверка домена с роутера (`nslookup` + `curl` + трассировка по спискам и `v2rayA`), просмотр `logread` и статуса `/etc/init.d/zapret2`.
- **UX:** тёмная и светлая темы, переключение языка `RU / EN`, экспорт отладочного снимка `Debug MD`.

## Требования

- OpenWrt 24.10+ (или совместимая прошивка с `uhttpd`, `ucode`, `curl`, `busybox`)
- Установленный **Zapret2** в `/opt/zapret2/` и служба `/etc/init.d/zapret2`

## Установка

### Вариант 1: быстрая установка по SSH
Скачайте `install.sh` на роутер (или скопируйте через SCP в `/tmp/install.sh`) и запустите:

```sh
chmod +x /tmp/install.sh
/tmp/install.sh
```

Либо напрямую с GitHub (подставьте актуальный URL вашего репозитория):
```sh
curl -fsSL https://raw.githubusercontent.com/NVReXD/zapret2-web/main/install.sh -o /tmp/install.sh && chmod +x /tmp/install.sh && /tmp/install.sh
```

После установки откройте в браузере `http://<LAN-IP-роутера>:2018` (например `http://192.168.1.1:2018`) и задайте пароль при первом входе.

> Установщик автоматически добавляет `/opt/zapret2-web` и `/etc/init.d/zapret2-web` в `/etc/sysupgrade.conf` для сохранения при обновлении прошивки.

## Обновление

Повторно запустите актуальный `install.sh` — настройки, пароль (`/opt/zapret2-web/data/auth.json`) и бэкапы сохранятся.

## Удаление

```sh
chmod +x /tmp/uninstall.sh
/tmp/uninstall.sh
```

Скрипт остановит и отключит службу, удалит `/opt/zapret2-web`, `/etc/init.d/zapret2-web`, задачу `cron` (если была включена) и очистит записи из `/etc/sysupgrade.conf`.

## Структура проекта

```text
zapret2-web/
├── install.sh                 # Self-contained установщик для OpenWrt
├── uninstall.sh               # Скрипт чистого удаления
├── build.ps1                  # Сборка install.sh из src/
├── CHANGELOG.md
├── LICENSE
└── src/
    ├── init.d/zapret2-web     # procd-скрипт запуска uhttpd на br-lan:2018
    ├── cgi-bin/
    │   ├── api                # CGI API на ucode
    │   └── cron-ipset.sh      # Скрипт автообновления ipset-all.txt
    └── www/
        ├── index.html
        ├── style.css
        └── app.js
```

## Сборка `install.sh` из исходников

При изменении файлов в `src/` пересоберите `install.sh`:
```powershell
.\build.ps1
```

## Лицензия

[MIT](LICENSE)
