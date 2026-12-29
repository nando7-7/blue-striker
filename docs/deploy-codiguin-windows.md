# Put `/codiguin` online on Windows Server 2022

The game already points to `https://brasilnorthrp.servegame.com/codiguin`.
The following starts the API locally on the VPS and puts Caddy in front of it
for HTTPS. Keep the API bound to localhost; expose only ports 80 and 443.

## One-time setup

1. Install the current Node.js LTS Windows MSI from <https://nodejs.org/en/download/>.
2. Download the official Caddy Windows binary from <https://caddyserver.com/download>.
   Put `caddy.exe` and this repo's `deploy/windows/Caddyfile` in `C:\caddy`.
3. Open PowerShell as Administrator and allow inbound web traffic in Windows
   Firewall:

   ```powershell
   New-NetFirewallRule -DisplayName 'Blue Striker web HTTP HTTPS' -Direction Inbound -Protocol TCP -LocalPort 80,443 -Action Allow
   ```

   Also allow TCP 80 and 443 in the VPS provider's firewall/security panel.
   The domain's A record must point to this VPS's public IPv4 address. If the
   address reported by `Resolve-DnsName brasilnorthrp.servegame.com` differs
   from the VPS public IP, fix the DNS record first.

## Start and check it

Open a PowerShell window on the VPS. Clone the repo if it is not already there,
then start the API. Enter a new, unique password when prompted; it is not saved
in the repository.

```powershell
git clone https://github.com/nando7-7/blue-striker.git C:\BlueStriker
Set-Location C:\BlueStriker
$securePassword = Read-Host 'Senha exclusiva do painel /codiguin' -AsSecureString
$env:BLUE_STRIKER_ADMIN_PASSWORD = [System.Net.NetworkCredential]::new('', $securePassword).Password
$env:BLUE_STRIKER_DATA_DIR = 'C:\ProgramData\BlueStriker\data'
$env:PORT = '8787'
node .\services\codes-api\server.mjs
```

Leave that PowerShell window open for this first check. In a second
Administrator PowerShell window, start Caddy:

```powershell
Set-Location C:\caddy
.\caddy.exe run --config C:\caddy\Caddyfile --adapter caddyfile
```

Caddy obtains and renews the HTTPS certificate automatically when the DNS
record points here and public TCP ports 80 and 443 reach this VPS. Keep the
Caddy window open for the first check.

From another device, open:

- Panel: <https://brasilnorthrp.servegame.com/codiguin>
- Health check: <https://brasilnorthrp.servegame.com/codiguin/health>

The health check should return `{"ok":true,...}`. Sign in with the password
entered when starting Node. Once both windows work, install Node and Caddy as
Windows services so they restart with the VPS; don't store the admin password
in a public file or the GitHub repository.

If `/codiguin/health` still does not load, check the VPS provider firewall,
Windows Firewall, DNS A record, and whether another program already occupies
ports 80 or 443. The earlier connection check from this workspace could not
reach either port, so the VPS-side network rules need to be checked.
