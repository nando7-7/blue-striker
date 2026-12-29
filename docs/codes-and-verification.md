# Blue Striker codes and verification service

`services/codes-api/` contains a dependency-free Node.js API and private web
panel for issuing one-time item codes and applying a verified badge. It stores
data in `services/codes-api/data/store.json` by default; set
`BLUE_STRIKER_DATA_DIR` to a durable directory outside the application folder
before running it as a VPS service.

## Local preview

PowerShell:

```powershell
$env:BLUE_STRIKER_ADMIN_PASSWORD = 'use-a-unique-password-of-at-least-16-characters'
$env:PORT = '8787'
node services/codes-api/server.mjs
```

Open `http://127.0.0.1:8787/codiguin`. The API binds to localhost so expose it
through an HTTPS reverse proxy on the VPS. Configure a long, unique admin
password as a Windows service secret; never put it in Git or in the game.
Keep the data directory backed up and restrict its Windows ACL to the service
account. Use TLS for every public request.

The default public route is `/codiguin`; the panel opens at
`https://your-domain/codiguin` and API routes live below that path. The
`BASE_PATH` environment variable can change the route prefix.

To connect a game build, set `blue_striker/rewards_api_url` in `project.godot`
to the HTTPS base URL including `/codiguin` (no trailing slash), then export the game again. The
game will register its install ID and nickname, fetch its mailbox and verified
status, redeem codes, and claim mail through the API. Leave the setting blank
for an offline build; the old local demo code remains available then.

The panel creates one-use codes for the first Pulse Rifle paint variants,
shows player IDs and nicknames that have opened the connected game, and lets
the administrator grant or remove verification. Generated code values are
shown once, so save them when displayed.

## Current limits before a public launch

- The current profile ID is a random per-install UUID, not an authenticated
  account. Players who reinstall or switch devices appear as new players. A
  modified client can claim another UUID. Do not use this version for paid
  items or valuable progression until an identity proof is added (for example,
  verified EOS tokens or a first-party account login).
- The seal currently appears for the local player in their profile card,
  lobby row, and kill feed. Other players' seal state is not yet transmitted
  through match snapshots. This project has no in-game text chat at present.
- Pulse Rifle paints can be equipped from the mailbox screen and tint the
  local first-person weapon. They are cosmetic inventory entries, not yet
  synchronized onto other players' weapon models.
- The JSON file store is suitable for a small prototype. For a public shop,
  migrate it to a transactional database and add backups, rate limits, and
  identity verification at the service boundary.
