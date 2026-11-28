/* cms-ev5 — richer event editing and an Event performance view for the CAHN CMS. */
(() => {
  const C = window.CMS;
  if (!C || !C.T || !C.T.events) return;
  const { sb, esc, toast } = C;
  const F = C.T.events.fields;
  const at = (key) => F.findIndex((f) => f[0] === key);
  const after = (key, ...rows) => { const i = at(key); rows = rows.filter((r) => at(r[0]) < 0); i < 0 ? F.push(...rows) : F.splice(i + 1, 0, ...rows); };
  const help = (key, text) => { const i = at(key); if (i >= 0) { const f = F[i]; while (f.length < 4) f.push(null); f[3] = text; } };

  help('registration_url', 'CRM registration portal link, e.g. https://portal.cahn.org.uk/carols — every Register button on the website goes here. Leave blank to show “Registration opens soon”.');
  help('image', 'Card image, 16:9 (1600×900 works best). Shown on event cards.');
  help('flyer', 'Full flyer — any shape. Shown uncropped at the top of the event page.');
  help('video_url', 'Optional single video (YouTube or MP4). For several clips use Highlights below.');
  help('speakers', 'Speakers: [{"name":"Dr …","role":"GP","photo":""}]');
  after('registration_url',
    ['registration_mode', 'select', ['external', 'onsite'], 'external = the CRM portal link above · onsite = a booking form on the event page that saves straight to the CRM'],
    ['learn_more_url', 'text', null, 'Where “Learn more” goes, e.g. /events/flagship/bhm (defaults to the event page)'],
    ['capacity', 'number', null, 'Optional. Onsite bookings beyond this go on the waiting list'],
    ['contact_email', 'text', null, 'Shown on the event page — use an official CAHN address, e.g. events@cahn.org.uk']);
  after('flyer', ['banner', 'image', null, 'Optional wide promotional banner']);
  after('speakers', ['hosts', 'json', null, 'Hosts and facilitators: [{"name":"…","role":"Host","photo":""}] (role can be Host, Facilitator or Chair)']);
  after('video_url',
    ['highlights', 'json', null, 'Video snippets, highlights and recordings: [{"title":"Highlights","url":"https://youtu.be/…","kind":"highlight"}] — kind: highlight, recording or snippet'],
    ['promo', 'json', null, 'Promotional materials to download: [{"title":"Poster (PDF)","url":"https://…","kind":"poster"}]']);
  after('featured',
    ['revenue_target_minor', 'number', null, 'Revenue target in pence (250000 = £2,500)'],
    ['revenue_reported_minor', 'number', null, 'Income recorded outside the website — CRM portal ticket sales, sponsorship — in pence'],
    ['attendance_reported', 'number', null, 'Attendance on the day (used in Event performance)']);

  // Sidebar entry
  const grp = (C.MENU || []).find((g) => /events/i.test(g[0]));
  if (grp && !grp[1].some((x) => x[0] === 'eventperf')) grp[1].push(['eventperf', 'Event performance', 'growth']);

  const gbp = (m) => (m == null ? '—' : '£' + (Number(m) / 100).toLocaleString('en-GB', { minimumFractionDigits: 0, maximumFractionDigits: 2 }));
  const pct = (a, b) => (b ? Math.round((a / b) * 100) + '%' : '—');
  C.views = C.views || {};
  C.views.eventperf = async () => {
    const v = document.querySelector('#view');
    if (!v) return;
    v.innerHTML = '<div class="spinner"></div>';
    const year = new Date().getFullYear();
    const { data, error } = await sb.rpc('admin_event_performance', { p_from: `${year - 1}-01-01`, p_to: `${year + 1}-12-31` });
    if (error) { v.innerHTML = `<div class="alert err">${esc(error.message)}</div>`; return; }
    const rows = (data || []).filter((r) => r.category !== 'Health Hour' || r.registrations || r.page_views);
    const sum = (k) => rows.reduce((a, r) => a + Number(r[k] || 0), 0);
    const tgt = rows.reduce((a, r) => a + Number(r.revenue_target_minor || 0), 0);
    v.innerHTML = `<div class="top"><h1>Event performance</h1><span class="note">Last year, this year and next · registrations, revenue and interest</span></div>
      <div class="kpis">
        <div class="kpi"><b>${sum('registrations').toLocaleString('en-GB')}</b><span>Website registrations</span></div>
        <div class="kpi"><b>${gbp(sum('total_revenue_minor'))}</b><span>Revenue recorded${tgt ? ` · ${pct(sum('total_revenue_minor'), tgt)} of target` : ''}</span></div>
        <div class="kpi"><b>${sum('register_clicks').toLocaleString('en-GB')}</b><span>Clicks to the CRM portal</span></div>
        <div class="kpi"><b>${sum('page_views').toLocaleString('en-GB')}</b><span>Event page views</span></div>
      </div>
      <div class="panel" style="overflow:auto"><table class="tbl"><thead><tr><th>Event</th><th>Date</th><th>Registrations</th><th>Attended</th><th>Clicks to portal</th><th>Views</th><th>Revenue</th><th>Target</th></tr></thead><tbody>
      ${rows.map((r) => `<tr data-id="${esc(r.event_id)}"><td><b>${esc(r.title)}</b><br><small class="note">${esc(r.category || '')}${r.is_flagship ? ' · major' : ''} · <span class="st ${esc(r.status)}">${esc(r.status)}</span></small></td>
        <td>${new Date(r.starts_at).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' })}</td>
        <td>${r.registrations}${r.capacity ? ` / ${r.capacity}` : ''}${r.waitlist ? ` <small class="note">+${r.waitlist} waiting</small>` : ''}</td>
        <td>${r.attendance_reported ?? r.attended}</td><td>${r.register_clicks}</td><td>${r.page_views}</td>
        <td>${gbp(r.total_revenue_minor)}${r.reported_revenue_minor ? ` <small class="note">(${gbp(r.reported_revenue_minor)} reported)</small>` : ''}</td>
        <td>${r.revenue_target_minor ? gbp(r.revenue_target_minor) + ` <small class="note">${pct(r.total_revenue_minor, r.revenue_target_minor)}</small>` : '—'}</td></tr>`).join('') || '<tr><td colspan="8">No events in this period yet.</td></tr>'}
      </tbody></table></div>
      <p class="note" style="margin-top:12px">Revenue = paid website bookings + income you record on the event (Revenue reported). Clicks to portal count every Register button press on the website. Open an event to add its target, reported income or attendance.</p>`;
    v.querySelectorAll('tr[data-id]').forEach((tr) => tr.addEventListener('click', async () => {
      const { data: ev } = await sb.from('events').select('*').eq('id', tr.dataset.id).maybeSingle();
      if (ev && C.edit) C.edit('events', ev, () => C.views.eventperf());
    }));
  };
})();
