// Copies CAHN-owned files (PDFs, flyers, images) from www.cahn.org.uk into Storage so the site hosts them itself.
// Auth: x-import-token must match a row in public.import_tokens (RLS: no public access; read with service role).
const URL_ = Deno.env.get('SUPABASE_URL')!;
const SR = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const H = { apikey: SR, Authorization: `Bearer ${SR}` };
const ALLOW = new Set(['www.cahn.org.uk', 'cahn.org.uk']);
const TYPES: Record<string, string> = { pdf: 'application/pdf', jpg: 'image/jpeg', jpeg: 'image/jpeg', png: 'image/png', webp: 'image/webp', gif: 'image/gif' };
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

Deno.serve(async (req) => {
  if (req.method !== 'POST') return new Response('POST only', { status: 405 });
  const tok = req.headers.get('x-import-token') || '';
  if (!/^[a-f0-9]{48}$/.test(tok)) return new Response('Forbidden', { status: 403 });
  const ok = await fetch(`${URL_}/rest/v1/import_tokens?select=token&token=eq.${tok}`, { headers: H }).then((r) => r.json()).catch(() => []);
  if (!Array.isArray(ok) || !ok.length) return new Response('Forbidden', { status: 403 });
  const { items = [] } = await req.json().catch(() => ({}));
  const out: any[] = [];
  for (const it of (items as any[]).slice(0, 12)) {
    try {
      const u = new URL(it.url);
      if (u.protocol !== 'https:' || !ALLOW.has(u.hostname)) { out.push({ url: it.url, error: 'host not allowed' }); continue; }
      const name = decodeURIComponent(u.pathname.split('/').pop() || 'file').toLowerCase().replace(/[^a-z0-9._-]+/g, '-');
      const ext = name.split('.').pop() || '';
      if (!TYPES[ext]) { out.push({ url: it.url, error: 'type not allowed' }); continue; }
      let r = await fetch(u.toString(), { headers: { 'User-Agent': 'CAHN-site-import/1.0' } });
      for (let k = 0; r.status === 429 && k < 3; k++) { await sleep(6000 * (k + 1)); r = await fetch(u.toString(), { headers: { 'User-Agent': 'CAHN-site-import/1.0' } }); }
      if (!r.ok) { out.push({ url: it.url, error: 'fetch ' + r.status }); continue; }
      const buf = new Uint8Array(await r.arrayBuffer());
      if (buf.byteLength > 40 * 1024 * 1024) { out.push({ url: it.url, error: 'too large' }); continue; }
      const key = `site/${u.pathname.split('/').slice(-3, -1).join('-')}-${name}`;
      const up = await fetch(`${URL_}/storage/v1/object/media/${key}`, { method: 'POST', headers: { ...H, 'Content-Type': TYPES[ext], 'x-upsert': 'true', 'cache-control': '31536000' }, body: buf });
      if (!up.ok) { out.push({ url: it.url, error: 'upload ' + up.status + ' ' + (await up.text()).slice(0, 120) }); continue; }
      out.push({ url: it.url, public: `${URL_}/storage/v1/object/public/media/${key}`, bytes: buf.byteLength });
      await sleep(2500);
    } catch (e) { out.push({ url: it?.url, error: String(e).slice(0, 120) }); }
  }
  return new Response(JSON.stringify(out), { headers: { 'Content-Type': 'application/json' } });
});
