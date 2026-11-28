// Public iCalendar feed for CAHN events. Read-only, published rows only.
// ?scope=health-hour | flagship | all | event&slug=<slug>
const URL_ = Deno.env.get('SUPABASE_URL')!;
const KEY = Deno.env.get('SUPABASE_ANON_KEY')!;
const SITE = 'https://cahn-redesign.vercel.app';
const esc = (s: string) => String(s ?? '').replace(/\\/g, '\\\\').replace(/\n/g, '\\n').replace(/([,;])/g, '\\$1');
const f = (d: string | number | Date) => new Date(d).toISOString().replace(/[-:]/g, '').replace(/\.\d{3}/, '');
const fold = (l: string) => { const out: string[] = []; while (l.length > 74) { out.push(l.slice(0, 74)); l = ' ' + l.slice(74); } out.push(l); return out.join('\r\n'); };

Deno.serve(async (req) => {
  const u = new URL(req.url);
  const scope = (u.searchParams.get('scope') || 'all').toLowerCase();
  const slug = u.searchParams.get('slug') || '';
  if (!/^(health-hour|flagship|all|event)$/.test(scope) || (slug && !/^[a-z0-9-]{1,120}$/.test(slug))) return new Response('Bad request', { status: 400 });
  let q = `${URL_}/rest/v1/events?select=id,slug,title,topic,summary,starts_at,ends_at,venue,address,online_url,registration_url,is_flagship,calendar_sync,event_series(slug)&status=eq.published&calendar_sync=eq.true&order=starts_at&starts_at=gte.${new Date(Date.now() - 30 * 864e5).toISOString()}&limit=200`;
  if (scope === 'flagship') q += '&is_flagship=eq.true';
  if (scope === 'event' && slug) q += `&slug=eq.${slug}`;
  const r = await fetch(q, { headers: { apikey: KEY, Authorization: `Bearer ${KEY}` } });
  let rows: any[] = r.ok ? await r.json() : [];
  if (scope === 'health-hour') rows = rows.filter((e) => e.event_series?.slug === 'health-hour');
  const name = scope === 'health-hour' ? 'CAHN Health Hour' : scope === 'flagship' ? 'CAHN flagship events' : 'CAHN events';
  const lines = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//CAHN//Events//EN', 'CALSCALE:GREGORIAN', 'METHOD:PUBLISH', `X-WR-CALNAME:${name}`, 'X-WR-TIMEZONE:Europe/London', 'REFRESH-INTERVAL;VALUE=DURATION:PT6H', 'X-PUBLISHED-TTL:PT6H'];
  for (const e of rows) {
    const hh = e.event_series?.slug === 'health-hour';
    const url = hh ? `${SITE}/events/health-hour` : `${SITE}/events/${e.slug}`;
    const end = e.ends_at || new Date(new Date(e.starts_at).getTime() + (hh ? 75 : 120) * 6e4).toISOString();
    const loc = hh ? 'Online (Zoom link emailed 30 minutes before)' : [e.venue, e.address].filter(Boolean).join(', ');
    const desc = [hh ? (e.topic ? `Topic: ${e.topic}` : 'Live health advice from Black doctors.') : (e.summary || ''), e.registration_url ? `Tickets: ${e.registration_url}` : '', url].filter(Boolean).join('\n');
    lines.push('BEGIN:VEVENT', `UID:${e.id}@cahn.org.uk`, `DTSTAMP:${f(Date.now())}`, `DTSTART:${f(e.starts_at)}`, `DTEND:${f(end)}`, fold(`SUMMARY:${esc(hh ? 'Health Hour' + (e.topic ? ': ' + e.topic : '') : e.title)}`), fold(`LOCATION:${esc(loc)}`), fold(`DESCRIPTION:${esc(desc)}`), fold(`URL:${url}`), 'BEGIN:VALARM', 'TRIGGER:-PT30M', 'ACTION:DISPLAY', 'DESCRIPTION:Starting soon', 'END:VALARM', 'END:VEVENT');
  }
  lines.push('END:VCALENDAR');
  return new Response(lines.join('\r\n'), { headers: { 'Content-Type': 'text/calendar; charset=utf-8', 'Content-Disposition': `inline; filename="${scope}.ics"`, 'Cache-Control': 'public, max-age=900', 'Access-Control-Allow-Origin': '*' } });
});
