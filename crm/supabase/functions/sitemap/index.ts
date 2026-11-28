// Public sitemap.xml and robots.txt for the CAHN website, built from published pages and events.
// Read-only: uses the public (anon) key, so it only ever sees what the website shows.
const URL_ = Deno.env.get('SUPABASE_URL')!;
const KEY = Deno.env.get('SUPABASE_ANON_KEY')!;
const get = (q: string) => fetch(`${URL_}/rest/v1/${q}`, { headers: { apikey: KEY, Authorization: `Bearer ${KEY}` } }).then(r => r.ok ? r.json() : []);
const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

Deno.serve(async (req) => {
  const u = new URL(req.url);
  const [settings, pages, events] = await Promise.all([
    get('settings?select=key,value&key=in.(site,seo)'),
    get('pages?select=path,updated_at,seo&status=eq.published'),
    get('events?select=slug,updated_at,starts_at,series_id,event_series(slug)&status=eq.published')
  ]);
  const S: Record<string, any> = Object.fromEntries((settings || []).map((r: any) => [r.key, r.value]));
  const base = String(u.searchParams.get('base') || S.site?.url || 'https://cahn-redesign.vercel.app').replace(/\/+$/, '');
  const hideAll = !!S.seo?.noindex_site;
  if (u.searchParams.has('robots')) {
    const body = hideAll ? 'User-agent: *\nDisallow: /\n' : `User-agent: *\nAllow: /\nDisallow: /admin\n\nSitemap: ${base}/sitemap.xml\n`;
    return new Response(body, { headers: { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'public, max-age=3600' } });
  }
  const urls: string[] = [];
  if (!hideAll) {
    for (const p of pages || []) {
      if (p.seo?.noindex) continue;
      const loc = p.path === 'home' ? base + '/' : `${base}/${p.path}`;
      urls.push(`<url><loc>${esc(loc)}</loc><lastmod>${String(p.updated_at).slice(0, 10)}</lastmod><priority>${p.path === 'home' ? '1.0' : p.path.includes('/') ? '0.6' : '0.8'}</priority></url>`);
    }
    for (const e of events || []) {
      if (e.event_series?.slug === 'health-hour' || !e.slug) continue;
      urls.push(`<url><loc>${esc(`${base}/events/${e.slug}`)}</loc><lastmod>${String(e.updated_at || e.starts_at).slice(0, 10)}</lastmod><priority>0.5</priority></url>`);
    }
  }
  const xml = `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls.join('\n')}\n</urlset>\n`;
  return new Response(xml, { headers: { 'Content-Type': 'application/xml; charset=utf-8', 'Cache-Control': 'public, max-age=3600' } });
});
