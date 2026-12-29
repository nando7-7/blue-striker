import http from 'node:http';
import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.dirname(fileURLToPath(import.meta.url));
const publicDir = path.join(root, 'public');
const dataDir = process.env.BLUE_STRIKER_DATA_DIR || path.join(root, 'data');
const dataFile = path.join(dataDir, 'store.json');
const port = Number(process.env.PORT || 8787);
const basePath = `/${String(process.env.BASE_PATH || 'codiguin').replace(/^\/+|\/+$/g, '')}`;
const adminPassword = process.env.BLUE_STRIKER_ADMIN_PASSWORD || '';
if (adminPassword.length < 16) throw new Error('Set BLUE_STRIKER_ADMIN_PASSWORD to a unique password of at least 16 characters.');

let store = { players: {}, codes: {} };
let writeQueue = Promise.resolve();
const sessions = new Map();
const loginAttempts = new Map();

function codeHash(code) { return createHash('sha256').update(String(code).toUpperCase().replace(/[^A-Z0-9]/g, '')).digest('hex'); }
function idOk(id) { return /^[a-f0-9]{16,64}$/i.test(String(id)); }
function json(res, status, body, headers = {}) {
  const payload = JSON.stringify(body);
  res.writeHead(status, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store', 'x-content-type-options': 'nosniff', ...headers });
  res.end(payload);
}
function equal(a, b) {
  const aa = Buffer.from(String(a)); const bb = Buffer.from(String(b));
  return aa.length === bb.length && timingSafeEqual(aa, bb);
}
async function body(req) {
  let raw = ''; for await (const part of req) { raw += part; if (raw.length > 16_384) throw new Error('request too large'); }
  return raw ? JSON.parse(raw) : {};
}
async function save() {
  writeQueue = writeQueue.then(async () => {
    await mkdir(dataDir, { recursive: true });
    const tmp = `${dataFile}.tmp`;
    await writeFile(tmp, JSON.stringify(store, null, 2), { mode: 0o600 });
    const { rename } = await import('node:fs/promises');
    await rename(tmp, dataFile);
  });
  return writeQueue;
}
function playerFor(id, name) {
  if (!store.players[id]) store.players[id] = { id, name, verified: false, mailbox: [], inventory: [], seen_at: Date.now() };
  const player = store.players[id];
  if (name) player.name = String(name).slice(0, 24);
  player.seen_at = Date.now();
  return player;
}
function session(req) {
  const token = /(?:^|; )bs_admin=([^;]+)/.exec(req.headers.cookie || '')?.[1] || '';
  const item = sessions.get(token);
  return item && item.expires > Date.now() ? { token, ...item } : null;
}
function admin(req, res) {
  const s = session(req);
  if (!s) { json(res, 401, { error: 'Faça login no painel.' }); return null; }
  if (req.method !== 'GET' && req.headers['x-bs-csrf'] !== s.csrf) { json(res, 403, { error: 'Sessão inválida.' }); return null; }
  return s;
}
function safePlayer(player) {
  return { id: player.id, name: player.name, verified: !!player.verified, seen_at: player.seen_at, inventory: player.inventory, mailbox: player.mailbox };
}

try { store = JSON.parse(await readFile(dataFile, 'utf8')); } catch { /* First start. */ }
if (!store.players || !store.codes) store = { players: {}, codes: {} };

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
  const route = url.pathname === basePath ? '/' : url.pathname.startsWith(`${basePath}/`) ? url.pathname.slice(basePath.length) : '';
  try {
    if (route === '/health' && req.method === 'GET') return json(res, 200, { ok: true, service: 'Blue Striker codes' });
    if (route === '/api/login' && req.method === 'POST') {
      const remote = req.socket.remoteAddress || 'unknown';
      const attempt = loginAttempts.get(remote) || { count: 0, since: Date.now() };
      if (Date.now() - attempt.since > 60_000) { attempt.count = 0; attempt.since = Date.now(); }
      if (attempt.count >= 8) return json(res, 429, { error: 'Muitas tentativas; tente novamente em um minuto.' });
      const input = await body(req); attempt.count++; loginAttempts.set(remote, attempt);
      if (!equal(input.password || '', adminPassword)) return json(res, 401, { error: 'Senha incorreta.' });
      loginAttempts.delete(remote);
      const token = randomBytes(32).toString('base64url'); const csrf = randomBytes(24).toString('base64url');
      sessions.set(token, { csrf, expires: Date.now() + 8 * 60 * 60 * 1000 });
      return json(res, 200, { csrf }, { 'set-cookie': `bs_admin=${token}; HttpOnly; SameSite=Strict; Path=/; Max-Age=28800${process.env.NODE_ENV === 'production' ? '; Secure' : ''}` });
    }
    if (route === '/api/logout' && req.method === 'POST') {
      const s = session(req); if (s) sessions.delete(s.token);
      return json(res, 200, { ok: true }, { 'set-cookie': 'bs_admin=; HttpOnly; SameSite=Strict; Path=/; Max-Age=0' });
    }
    if (route === '/api/player/sync' && req.method === 'POST') {
      const input = await body(req); if (!idOk(input.player_id)) return json(res, 400, { error: 'ID de jogador inválido.' });
      const p = playerFor(input.player_id, input.name); await save(); return json(res, 200, safePlayer(p));
    }
    if (route === '/api/redeem' && req.method === 'POST') {
      const input = await body(req); if (!idOk(input.player_id)) return json(res, 400, { error: 'ID de jogador inválido.' });
      const key = codeHash(input.code || ''); const entry = store.codes[key];
      if (!entry || entry.used_at) return json(res, 400, { error: 'Código inválido, expirado ou já resgatado.' });
      const player = playerFor(input.player_id, input.name || 'Jogador');
      entry.used_at = Date.now(); entry.used_by = player.id;
      const mail = { id: randomBytes(12).toString('hex'), item_id: entry.item_id, name: entry.item_name, description: entry.description, received_unix: Math.floor(Date.now() / 1000), claimed: false };
      player.mailbox.push(mail); await save(); return json(res, 200, { ok: true, message: 'Resgate concluído! Confira o correio.', player: safePlayer(player) });
    }
    if (route === '/api/mail/claim' && req.method === 'POST') {
      const input = await body(req); if (!idOk(input.player_id)) return json(res, 400, { error: 'ID de jogador inválido.' });
      const player = store.players[input.player_id]; if (!player) return json(res, 404, { error: 'Perfil não encontrado.' });
      const mail = player.mailbox.find(item => item.id === input.mail_id);
      if (!mail) return json(res, 404, { error: 'Mensagem não encontrada.' });
      if (mail.claimed) return json(res, 409, { error: 'Esse item já foi recebido.' });
      mail.claimed = true;
      if (!player.inventory.includes(mail.item_id)) player.inventory.push(mail.item_id);
      await save(); return json(res, 200, { ok: true, message: 'Item recebido e guardado no inventário.', player: safePlayer(player) });
    }
    if (route.startsWith('/api/admin/')) {
      const s = admin(req, res); if (!s) return;
      if (route === '/api/admin/players' && req.method === 'GET') {
        const players = Object.values(store.players).map(safePlayer).sort((a, b) => b.seen_at - a.seen_at);
        return json(res, 200, { players });
      }
      if (route === '/api/admin/verify' && req.method === 'POST') {
        const input = await body(req); if (!idOk(input.player_id)) return json(res, 400, { error: 'ID de jogador inválido.' });
        const player = store.players[input.player_id]; if (!player) return json(res, 404, { error: 'Jogador ainda não apareceu no jogo.' });
        player.verified = input.verified === true; await save(); return json(res, 200, { player: safePlayer(player) });
      }
      if (route === '/api/admin/codes' && req.method === 'POST') {
        const input = await body(req); const itemId = String(input.item_id || ''); const itemName = String(input.item_name || '').slice(0, 64);
        const count = Math.max(1, Math.min(100, Number(input.count || 1)));
        if (!/^[a-z0-9_]{2,48}$/.test(itemId) || !itemName) return json(res, 400, { error: 'Recompensa inválida.' });
        const generated = [];
        for (let i = 0; i < count; i++) {
          let code; let key;
          do { code = `BS-${randomBytes(5).toString('hex').toUpperCase()}`; key = codeHash(code); } while (store.codes[key]);
          store.codes[key] = { item_id: itemId, item_name: itemName, description: String(input.description || 'Recompensa do Blue Striker').slice(0, 160), created_at: Date.now(), used_at: 0, used_by: '' };
          generated.push(code);
        }
        await save(); return json(res, 201, { codes: generated });
      }
      if (route === '/api/admin/codes' && req.method === 'GET') {
        const codes = Object.values(store.codes).map(c => ({ item_id: c.item_id, item_name: c.item_name, created_at: c.created_at, used_at: c.used_at, used_by: c.used_by }));
        return json(res, 200, { codes });
      }
      return json(res, 404, { error: 'Rota administrativa não encontrada.' });
    }
    if (route === '/' || route === '/admin') {
      const html = await readFile(path.join(publicDir, 'admin.html'));
      res.writeHead(200, { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store', 'x-content-type-options': 'nosniff', 'content-security-policy': "default-src 'self'; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'; connect-src 'self'; img-src 'self' data:; object-src 'none'; base-uri 'none'; frame-ancestors 'none'" });
      return res.end(html);
    }
    return json(res, 404, { error: 'Não encontrado.' });
  } catch (error) {
    return json(res, error.message === 'request too large' ? 413 : 400, { error: error.message === 'request too large' ? 'Solicitação grande demais.' : 'Não foi possível processar a solicitação.' });
  }
});
server.listen(port, '127.0.0.1', () => console.log(`Blue Striker codes API listening on 127.0.0.1:${port}`));
