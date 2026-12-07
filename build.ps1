$ErrorActionPreference = 'Stop'
$base = $PSScriptRoot

function Read-LF($p) {
    return ([System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8) -replace "`r`n", "`n").TrimEnd("`n")
}

$init = Read-LF "$base\src\init.d\zapret2-web"
$api  = Read-LF "$base\src\cgi-bin\api"
$cron = Read-LF "$base\src\cgi-bin\cron-ipset.sh"
$html = Read-LF "$base\src\www\index.html"
$css  = Read-LF "$base\src\www\style.css"
$js   = Read-LF "$base\src\www\app.js"

$sb = [System.Text.StringBuilder]::new()
[void]$sb.Append("#!/bin/sh`nset -e`n`n")
[void]$sb.Append("APP_DIR=`"/opt/zapret2-web`"`n")
[void]$sb.Append("WWW_DIR=`"`$APP_DIR/www`"`n")
[void]$sb.Append("CGI_DIR=`"`$WWW_DIR/cgi-bin`"`n")
[void]$sb.Append("INIT_SCRIPT=`"/etc/init.d/zapret2-web`"`n")
[void]$sb.Append("SYSUPGRADE_CONF=`"/etc/sysupgrade.conf`"`n`n")
[void]$sb.Append("for cmd in uhttpd ucode curl; do`n")
[void]$sb.Append("`tif ! command -v `"`$cmd`" >/dev/null 2>&1; then`n")
[void]$sb.Append("`t`techo `"ERROR: Required command '`$cmd' not found!`" >&2`n")
[void]$sb.Append("`t`texit 1`n")
[void]$sb.Append("`tfi`n")
[void]$sb.Append("done`n`n")
[void]$sb.Append("echo `"Installing Zapret2 Web to `$APP_DIR...`"`n")
[void]$sb.Append("mkdir -p `"`$WWW_DIR`" `"`$CGI_DIR`" `"`$APP_DIR/cgi-bin`" `"`$APP_DIR/data`"`n`n")

[void]$sb.Append("cat << 'EOF_Z2W_INIT' > `"`$INIT_SCRIPT`"`n$init`nEOF_Z2W_INIT`nchmod 755 `"`$INIT_SCRIPT`"`n`n")
[void]$sb.Append("cat << 'EOF_Z2W_API' > `"`$CGI_DIR/api`"`n$api`nEOF_Z2W_API`nchmod 755 `"`$CGI_DIR/api`"`n`n")
[void]$sb.Append("cat << 'EOF_Z2W_CRON' > `"`$APP_DIR/cgi-bin/cron-ipset.sh`"`n$cron`nEOF_Z2W_CRON`nchmod 755 `"`$APP_DIR/cgi-bin/cron-ipset.sh`"`n`n")
[void]$sb.Append("cat << 'EOF_Z2W_HTML' > `"`$WWW_DIR/index.html`"`n$html`nEOF_Z2W_HTML`nchmod 644 `"`$WWW_DIR/index.html`"`n`n")
[void]$sb.Append("cat << 'EOF_Z2W_CSS' > `"`$WWW_DIR/style.css`"`n$css`nEOF_Z2W_CSS`nchmod 644 `"`$WWW_DIR/style.css`"`n`n")
[void]$sb.Append("cat << 'EOF_Z2W_JS' > `"`$WWW_DIR/app.js`"`n$js`nEOF_Z2W_JS`nchmod 644 `"`$WWW_DIR/app.js`"`n`n")

[void]$sb.Append("if [ -f `"`$SYSUPGRADE_CONF`" ]; then`n")
[void]$sb.Append("`tgrep -qxF `"/opt/zapret2-web`" `"`$SYSUPGRADE_CONF`" || echo `"/opt/zapret2-web`" >> `"`$SYSUPGRADE_CONF`"`n")
[void]$sb.Append("`tgrep -qxF `"/etc/init.d/zapret2-web`" `"`$SYSUPGRADE_CONF`" || echo `"/etc/init.d/zapret2-web`" >> `"`$SYSUPGRADE_CONF`"`n")
[void]$sb.Append("fi`n`n")
[void]$sb.Append("`"`$INIT_SCRIPT`" enable`n")
[void]$sb.Append("`"`$INIT_SCRIPT`" restart`n`n")
[void]$sb.Append("LAN_IP=`$(ubus call network.interface.lan status 2>/dev/null | jsonfilter -e '@[`"ipv4-address`"][0].address' 2>/dev/null || ip -4 -o addr show dev br-lan 2>/dev/null | awk '{split(`$4,a,`"/`"); print a[1]; exit}')`n")
[void]$sb.Append("echo `"`"`n")
[void]$sb.Append("echo `"Zapret2 Web installed and started!`"`n")
[void]$sb.Append("echo `"Open in browser: http://`${LAN_IP:-192.168.1.1}:2018`"`n")

[System.IO.File]::WriteAllText("$base\install.sh", $sb.ToString(), (New-Object System.Text.UTF8Encoding $false))
Write-Output "Built install.sh ($($sb.Length) bytes)"
