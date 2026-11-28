/* cms-soc — Social engagement: clicks to, shares on and visits from each social platform,
   for the Health Hour and Events pages (CRM analytics, from web_events via admin_social_performance). */
(() => {
  const C = window.CMS;
  if (!C) return;
  const { sb, esc } = C;
  const M = C.MENU || [], g = M.find((x) => /insight|analytic|report|crm/i.test(x[0])) || M.find((x) => /event/i.test(x[0])) || M[0];
  if (g && !g[1].some((x) => x[0] === 'live')) g[1].unshift(['live', 'Live event tracker', 'chart']);
  if (g && !g[1].some((x) => x[0] === 'social')) g[1].push(['social', 'Social engagement', 'chart']);
  const COL = { YouTube: '#FF0000', Facebook: '#0866FF', LinkedIn: '#0A66C2', Instagram: '#E4405F', X: '#000000', TikTok: '#010101', Zoom: '#0B5CFF', WhatsApp: '#25D366' };
  C.views = C.views || {};
  /* Live event tracker: every event and Health Hour session in one place, updating as it happens */
  let liveTimer = 0, liveChan = null;
  C.views.live = async () => {
    const v = document.querySelector('#view'); if (!v) return;
    clearInterval(liveTimer); if (liveChan) { try { sb.removeChannel(liveChan); } catch {} liveChan = null; }
    let scope = 'all', when = 'upcoming', prev = {}, busy = false;
    delete v.dataset.lv;
    v.innerHTML = '<div class="spinner"></div>';
    const n = (x) => Number(x || 0).toLocaleString('en-GB');
    const day = (d) => new Date(d).toLocaleDateString('en-GB', { weekday: 'short', day: 'numeric', month: 'short', year: 'numeric', timeZone: 'Europe/London' });
    const cell = (id, k, val) => { const key = id + k, ch = prev[key] !== undefined && prev[key] !== val; prev[key] = val; return `<td class="lv-n${ch ? ' lv-up' : ''}">${n(val)}</td>`; };
    const load = async () => {
      if (busy) return;
      busy = true;
      let res;
      try { res = await Promise.all([sb.rpc('admin_live_tracker', { p_days_back: 120 }), sb.rpc('admin_live_summary')]); } finally { busy = false; }
      if (v.dataset.lv && !v.querySelector('[data-live]')) return stop();
      const [{ data: rows, error }, { data: sum }] = res;
      if (error) { v.innerHTML = `<div class="top"><h1>Live event tracker</h1></div><div class="c-card"><p>${esc(error.message)}</p></div>`; return; }
      const s = (sum && sum[0]) || {};
      const now = Date.now();
      const list = (rows || []).filter((r) => (scope === 'all' || (scope === 'hh') === !!r.is_health_hour) && (when === 'upcoming' ? new Date(r.starts_at).getTime() >= now - 864e5 : new Date(r.starts_at).getTime() < now));
      if (when === 'past') list.reverse();
      const t = list.reduce((a, r) => ({ reg: a.reg + +r.registrations, att: a.att + +r.attended + (+r.attendance_reported || 0), clk: a.clk + +r.register_clicks, pv: a.pv + +r.page_views, soc: a.soc + +r.social_clicks + +r.shares }), { reg: 0, att: 0, clk: 0, pv: 0, soc: 0 });
      v.dataset.lv = '1';
      v.innerHTML = `<style>.lv-dot{display:inline-block;width:9px;height:9px;border-radius:50%;background:#16a34a;margin-right:8px;box-shadow:0 0 0 0 rgba(22,163,74,.5);animation:lvp 1.8s infinite}@keyframes lvp{70%{box-shadow:0 0 0 8px rgba(22,163,74,0)}100%{box-shadow:0 0 0 0 rgba(22,163,74,0)}}.lv-n{font-variant-numeric:tabular-nums;text-align:right}.lv-up{animation:lvf 1.6s}@keyframes lvf{0%{background:#fff3b0}100%{background:transparent}}.lv-seg{display:inline-flex;border:1px solid var(--line);border-radius:999px;overflow:hidden}.lv-seg button{border:0;background:#fff;padding:7px 14px;font:600 .82rem var(--f-head)}.lv-seg button[aria-pressed=true]{background:var(--ink);color:#fff}.lv-hh{display:inline-block;font:700 .62rem var(--f-head);letter-spacing:.08em;text-transform:uppercase;background:#e8f5ec;color:var(--green-d);padding:3px 7px;border-radius:999px;margin-left:6px}</style>
        <div class="top" data-live><h1><span class="lv-dot" aria-hidden="true"></span>Live event tracker</h1>
          <div style="display:flex;gap:8px;flex-wrap:wrap;align-items:center"><span class="lv-seg" role="group" aria-label="Events">${[['all', 'All'], ['hh', 'Health Hour'], ['ev', 'Other events']].map(([k, l]) => `<button type="button" data-scope="${k}" aria-pressed="${k === scope}">${l}</button>`).join('')}</span>
          <span class="lv-seg" role="group" aria-label="When">${[['upcoming', 'Upcoming'], ['past', 'Past']].map(([k, l]) => `<button type="button" data-when="${k}" aria-pressed="${k === when}">${l}</button>`).join('')}</span>
          <small style="color:var(--muted)" aria-live="polite">Updated ${new Date().toLocaleTimeString('en-GB')}</small></div></div>
        <div class="kpis"><div class="kpi"><b>${n(t.reg)}</b><span>Registrations (shown events)</span></div><div class="kpi"><b>${n(t.att)}</b><span>Attended (checked in + reported)</span></div><div class="kpi"><b>${n(s.hh_subscribers)}</b><span>Health Hour sign-ups · ${n(s.hh_new_7d)} new this week</span></div><div class="kpi"><b>${n(t.soc)}</b><span>Social clicks and shares (shown events)</span></div></div>
        <div class="kpis" style="margin-top:-8px"><div class="kpi"><b>${n(s.registrations_24h)}</b><span>Registrations, last 24 hours</span></div><div class="kpi"><b>${n(s.register_clicks_24h)}</b><span>Register clicks, last 24 hours</span></div><div class="kpi"><b>${n(s.social_24h)}</b><span>Social activity, last 24 hours</span></div><div class="kpi"><b>${n(s.page_views_24h)}</b><span>Page views, last 24 hours</span></div></div>
        <div class="panel" style="overflow:auto"><table class="tbl"><thead><tr><th>Event</th><th>Date</th><th style="text-align:right">Registered</th><th style="text-align:right">Attended</th><th style="text-align:right">Register clicks</th><th style="text-align:right">Page views</th><th style="text-align:right">Social</th><th style="text-align:right">Shares</th><th style="text-align:right">Video plays</th></tr></thead>
        <tbody>${list.map((r) => `<tr><td><b>${esc(r.is_health_hour && r.topic ? r.topic : r.title)}</b>${r.is_health_hour ? '<span class="lv-hh">Health Hour</span>' : ''}${r.status !== 'published' ? ` <span class="st ${esc(r.status)}">${esc(r.status)}</span>` : ''}</td><td>${esc(day(r.starts_at))}</td>${cell(r.event_id, 'reg', +r.registrations).replace('</td>', r.capacity ? ` <small style="color:var(--muted)">/ ${n(r.capacity)}</small></td>` : '</td>')}${cell(r.event_id, 'att', +r.attended + (+r.attendance_reported || 0))}${cell(r.event_id, 'clk', +r.register_clicks)}${cell(r.event_id, 'pv', +r.page_views)}${cell(r.event_id, 'soc', +r.social_clicks)}${cell(r.event_id, 'sh', +r.shares)}${cell(r.event_id, 'vid', +r.video_plays)}</tr>`).join('') || '<tr><td colspan="9">No events in this view.</td></tr>'}</tbody></table></div>
        <p class="note" style="margin-top:10px">Registrations and attendance come from CAHN's own registration records and update the moment they change. Register clicks count people who pressed Register and went to the registration portal. Health Hour sign-ups are subscribers who opted in to the Zoom link. Figures refresh automatically every 15 seconds.</p>`;
      v.querySelectorAll('[data-scope]').forEach((b) => b.onclick = () => { scope = b.dataset.scope; load(); });
      v.querySelectorAll('[data-when]').forEach((b) => b.onclick = () => { when = b.dataset.when; load(); });
    };
    const stop = () => { clearInterval(liveTimer); if (liveChan) { try { sb.removeChannel(liveChan); } catch {} liveChan = null; } };
    await load();
    liveTimer = setInterval(() => { if (!document.querySelector('#view [data-live]')) return stop(); if (!document.hidden) load(); }, 15000);
    try {
      let t = 0; const soon = () => { clearTimeout(t); t = setTimeout(load, 600); };
      liveChan = sb.channel('cms-live').on('postgres_changes', { event: '*', schema: 'public', table: 'event_registrations' }, soon).on('postgres_changes', { event: '*', schema: 'public', table: 'subscribers' }, soon).subscribe();
    } catch {}
  };

  C.views.social = async () => {
    const v = document.querySelector('#view'); if (!v) return;
    let days = 90, section = '';
    const load = async () => {
      v.innerHTML = '<div class="spinner"></div>';
      const { data, error } = await sb.rpc('admin_social_performance', { p_days: days });
      if (error) { v.innerHTML = `<div class="top"><h1>Social engagement</h1></div><div class="c-card"><p>${esc(error.message)}</p></div>`; return; }
      const rows = (data || []).filter((r) => !section || r.section === section);
      const by = {};
      rows.forEach((r) => { const p = r.platform || 'Other'; by[p] = by[p] || { clicks: 0, visits: 0, shares: 0 }; by[p].clicks += +r.clicks; by[p].visits += +r.visits; by[p].shares += +r.shares; });
      const plats = Object.entries(by).sort((a, b) => (b[1].clicks + b[1].visits) - (a[1].clicks + a[1].visits));
      const tot = plats.reduce((t, [, x]) => ({ clicks: t.clicks + x.clicks, visits: t.visits + x.visits, shares: t.shares + x.shares }), { clicks: 0, visits: 0, shares: 0 });
      const max = Math.max(1, ...plats.map(([, x]) => x.clicks + x.visits + x.shares));
      v.innerHTML = `<div class="top"><h1>Social engagement</h1>
          <div style="display:flex;gap:8px;flex-wrap:wrap">
            <select id="so-sec" aria-label="Pages"><option value="">All pages</option>${['Health Hour', 'Events', 'Other pages'].map((s) => `<option ${s === section ? 'selected' : ''}>${s}</option>`).join('')}</select>
            <select id="so-d" aria-label="Period">${[[30, 'Last 30 days'], [90, 'Last 90 days'], [365, 'Last 12 months']].map(([d, l]) => `<option value="${d}" ${d === days ? 'selected' : ''}>${l}</option>`).join('')}</select>
            <button class="btn btn-ghost btn-sm" id="so-csv">Export CSV</button></div></div>
        <div class="kpis"><div class="kpi"><b>${tot.clicks}</b><span>Clicks to social channels</span></div><div class="kpi"><b>${tot.visits}</b><span>Visits arriving from social</span></div><div class="kpi"><b>${tot.shares}</b><span>Shares</span></div><div class="kpi"><b>${plats.length}</b><span>Platforms with activity</span></div></div>
        <div class="panel" style="padding:18px;margin-bottom:16px">${plats.length ? plats.map(([p, x]) => { const n = x.clicks + x.visits + x.shares; return `<div style="display:grid;grid-template-columns:110px 1fr 140px;gap:12px;align-items:center;margin:8px 0"><b style="font-size:.9rem">${esc(p)}</b><div style="height:10px;border-radius:6px;background:#f0ece4;overflow:hidden"><i style="display:block;height:100%;width:${(n / max * 100).toFixed(1)}%;background:${COL[p] || '#16130f'}"></i></div><span style="font-size:.82rem;color:var(--muted)">${x.clicks} clicks · ${x.visits} visits · ${x.shares} shares</span></div>`; }).join('') : '<p style="margin:0">No social activity recorded in this period yet. Clicks on YouTube, Facebook, LinkedIn, Instagram, X, TikTok, Zoom and WhatsApp links are counted from now on, as are visits that arrive from those sites or with a utm_source tag.</p>'}</div>
        <div class="panel" style="overflow:auto"><table class="tbl"><thead><tr><th>Platform</th><th>Pages</th><th>Clicks</th><th>Visits</th><th>Shares</th><th>Last activity</th></tr></thead><tbody>${rows.map((r) => `<tr><td>${esc(r.platform)}</td><td>${esc(r.section)}</td><td>${r.clicks}</td><td>${r.visits}</td><td>${r.shares}</td><td>${r.last_at ? new Date(r.last_at).toLocaleString('en-GB', { dateStyle: 'medium', timeStyle: 'short' }) : ''}</td></tr>`).join('') || '<tr><td colspan="6">Nothing yet.</td></tr>'}</tbody></table></div>
        <p class="note" style="margin-top:10px">Tip: add <code>?utm_source=instagram</code> (or facebook, linkedin, x, tiktok, youtube, whatsapp) to links you post, so visits are credited even when the app hides where people came from. Follower counts and post reach live in each platform's own insights.</p>`;
      v.querySelector('#so-d').onchange = (e) => { days = +e.target.value; load(); };
      v.querySelector('#so-sec').onchange = (e) => { section = e.target.value; load(); };
      v.querySelector('#so-csv').onclick = () => {
        const csv = [['platform', 'pages', 'clicks', 'visits', 'shares', 'last_activity'], ...rows.map((r) => [r.platform, r.section, r.clicks, r.visits, r.shares, r.last_at || ''])].map((l) => l.map((x) => `"${String(x).replace(/"/g, '""')}"`).join(',')).join('\n');
        const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([csv], { type: 'text/csv' })); a.download = `social-engagement-${days}d.csv`; a.click();
      };
    };
    load();
  };
})();
