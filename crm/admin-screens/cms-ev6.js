/* cms-ev6 — Video testimonials and the Homepage globe in the CAHN CMS. */
(() => {
  const C = window.CMS;
  if (!C || !C.T) return;
  const { sb, esc, toast } = C;

  // Video testimonials: a normal CMS list (upload, replace, reorder, publish)
  C.T.testimonials = {
    label: 'Video testimonials', icon: 'video', title: 'title',
    sub: (e) => [e.person_name, e.programme || e.page_path].filter(Boolean).join(' · '),
    thumb: 'poster', order: ['page_path'],
    fields: [
      ['title', 'text', null, 'Short headline, e.g. "Finding support after a stroke"'],
      ['person_name', 'text', null, 'Who is speaking (leave blank if they prefer not to be named)'],
      ['person_role', 'text', null, 'e.g. Community connector, Salford'],
      ['description', 'textarea', null, 'One or two sentences shown under the video'],
      ['video_url', 'file', null, 'Upload an MP4 (under 50 MB works best) or paste a YouTube link. Replace it at any time.'],
      ['poster', 'image', null, 'Thumbnail. Optional for YouTube — its own thumbnail is used'],
      ['page_path', 'pagepath', null, 'The service, programme, campaign or initiative page it appears on'],
      ['programme', 'text', null, 'Label shown on the card, e.g. Core20PLUS5 Community Connector Programme'],
      ['sort', 'number', null, 'Order on the page (lower first)'],
      ['status', 'select', ['published', 'draft', 'archived']]
    ]
  };
  const add = (group, item) => { const g = (C.MENU || []).find((x) => new RegExp(group, 'i').test(x[0])); if (g && !g[1].some((x) => x[0] === item[0])) g[1].push(item); };
  add('resources', ['testimonials', 'Video testimonials', 'video']);
  add('design', ['heroglobe', 'Homepage globe', 'home']);

  // Homepage globe: people, photos and regions
  const REG = [['europe', 'UK & Europe'], ['africa', 'Africa'], ['caribbean', 'The Caribbean'], ['namerica', 'North America'], ['samerica', 'South America'], ['asia', 'Asia'], ['oceania', 'Oceania'], ['antarctica', 'Antarctica']];
  const U = (id, w) => `https://images.unsplash.com/photo-${id}?w=${w}&h=${w}&fit=crop&crop=faces&q=72&auto=format`;
  async function builtIn() {
    const { data } = await sb.from('settings').select('value').eq('key', 'hero').maybeSingle();
    const faces = ((data && data.value && data.value.home) || {}).faces || [];
    const cahn = [['Manchester', 53.48, -2.24, 'europe'], ['London', 51.51, -0.13, 'europe'], ['Birmingham', 52.49, -1.89, 'europe'], ['Leeds', 53.8, -1.55, 'europe'], ['Liverpool', 53.41, -2.98, 'europe'], ['Accra', 5.6, -0.19, 'africa'], ['Kumasi', 6.69, -1.62, 'africa']]
      .map(([place, lat, lng, region], i) => faces[i] && { name: 'CAHN community', role: 'At a CAHN event', place, region, lat, lng, photo: faces[i], credit: 'CAHN' }).filter(Boolean);
    const stock = [['1743866356146-19096d401273', 'Community member', 'Lagos', 'africa', 6.52, 3.38], ['1678695972687-033fa0bdbac9', 'Doctor', 'Nairobi', 'africa', -1.29, 36.82], ['1666886573419-aaaca27447de', 'Clinicians', 'Johannesburg', 'africa', -26.2, 28.05], ['1622253692010-333f2da6031d', 'Clinician', 'Kingston', 'caribbean', 18.0, -76.8], ['1761234852472-85aeea9c3eac', 'Nurse', 'Bridgetown', 'caribbean', 13.1, -59.6], ['1643297654416-05795d62e39c', 'GP', 'Port of Spain', 'caribbean', 10.66, -61.5], ['1666887360742-974c8fce8e6b', 'Clinician', 'Toronto', 'namerica', 43.65, -79.38], ['1765005204058-10418f5123c5', 'Health professional', 'New York', 'namerica', 40.71, -74.0], ['1579165466949-3180a3d056d5', 'Researcher', 'Atlanta', 'namerica', 33.75, -84.39], ['1783408355447-b01a88767e6a', 'Community health workers', 'Salvador', 'samerica', -12.97, -38.5], ['1666887360680-9dc27a1d2753', 'Blood-pressure check', 'São Paulo', 'samerica', -23.55, -46.63], ['1691139601099-932c01ec198b', 'Nurse', 'Dubai', 'asia', 25.2, 55.27], ['1536064479547-7ee40b74b807', 'Doctor with a young patient', 'Singapore', 'asia', 1.35, 103.82], ['1795535061862-d9e942373a61', 'Nurse', 'Sydney', 'oceania', -33.87, 151.21], ['1643297653753-2d3f459edc6b', 'Doctor', 'Auckland', 'oceania', -36.85, 174.76]]
      .map(([id, role, place, region, lat, lng]) => ({ name: role, role, place, region, lat, lng, photo: U(id, 640), thumb: U(id, 160), credit: 'Unsplash' }));
    const d = { Lagos: 'Community voices shape the care we campaign for.', Nairobi: 'Doctors across Africa share our goal of fairer care.', Johannesburg: 'Clinicians working side by side to close health gaps.', Kingston: 'Caribbean clinicians bring care close to home.', Bridgetown: 'Nurses are the backbone of Caribbean health services.', 'Port of Spain': 'Family doctors are often the first door to care.', Toronto: 'Part of a diaspora facing shared health challenges.', 'New York': 'Health professionals tackling the same inequalities.', Atlanta: 'Research that turns lived experience into evidence.', Salvador: 'Community health workers reach people where they live.', 'São Paulo': 'Simple checks, like blood pressure, save lives.', Dubai: 'Black nurses and carers work in every region.', Singapore: 'Caring for children and young people.', Sydney: 'The same commitment to fair care, on every continent.', Auckland: 'Healthcare professionals connected across the globe.' };
    return [...cahn.map((p) => ({ ...p, desc: 'Members of our community at a CAHN event.' })), ...stock.map((p) => ({ ...p, desc: d[p.place] || '' }))];
  }
  C.views = C.views || {};
  C.views.heroglobe = async () => {
    const v = document.querySelector('#view'); if (!v) return;
    v.innerHTML = '<div class="spinner"></div>';
    const { data } = await sb.from('settings').select('value').eq('key', 'hero_globe').maybeSingle();
    const cfg = (data && data.value) || {};
    let people = Array.isArray(cfg.people) ? cfg.people.slice() : [];
    const row = (p, i) => `<tr data-i="${i}">
      <td><img class="thumb" src="${esc(p.thumb || p.photo || '')}" alt=""></td>
      <td><input data-k="photo" value="${esc(p.photo || '')}" placeholder="Photo URL" style="min-width:200px"><label class="btn btn-ghost btn-sm" style="margin-top:6px">Upload<input type="file" accept="image/*" data-up hidden></label></td>
      <td><input data-k="role" value="${esc(p.role || '')}" placeholder="e.g. Nurse"><input data-k="name" value="${esc(p.name || '')}" placeholder="Name (optional)" style="margin-top:6px"><input data-k="desc" value="${esc(p.desc || '')}" placeholder="Short description shown on hover" maxlength="90" style="margin-top:6px;min-width:220px"></td>
      <td><input data-k="place" value="${esc(p.place || '')}" placeholder="City"><select data-k="region" style="margin-top:6px">${REG.map(([k, l]) => `<option value="${k}" ${p.region === k ? 'selected' : ''}>${l}</option>`).join('')}</select></td>
      <td><input data-k="lat" type="number" step="0.01" value="${esc(p.lat ?? '')}" placeholder="Latitude" style="width:110px"><input data-k="lng" type="number" step="0.01" value="${esc(p.lng ?? '')}" placeholder="Longitude" style="width:110px;margin-top:6px"></td>
      <td><select data-k="credit"><option ${p.credit === 'CAHN' ? 'selected' : ''}>CAHN</option><option ${p.credit === 'Unsplash' ? 'selected' : ''}>Unsplash</option><option ${p.credit && !/^(CAHN|Unsplash)$/.test(p.credit) ? 'selected' : ''} value="${esc(p.credit && !/^(CAHN|Unsplash)$/.test(p.credit) ? p.credit : 'Other')}">${esc(p.credit && !/^(CAHN|Unsplash)$/.test(p.credit) ? p.credit : 'Other')}</option></select></td>
      <td><button class="btn btn-ghost btn-sm" data-del style="color:var(--red)">Remove</button></td></tr>`;
    const render = () => {
      v.innerHTML = `<div class="top"><h1>Homepage globe</h1><a class="btn btn-ghost btn-sm" href="/" target="_blank" rel="noopener">View homepage ↗</a></div>
        <div class="c-card" style="margin-bottom:14px"><p class="c-sub" style="margin:0">The people shown on the homepage globe. Faces appear in black and white until a visitor points at them. ${people.length ? '' : '<b>No people saved yet — the website is showing the built-in set (CAHN event photos plus licensed Unsplash photos). Click “Start from the built-in set” to edit it.</b>'} Only use photos CAHN has permission to publish; credit stock photos as Unsplash.</p>
          <div class="field" style="margin-top:12px;max-width:640px"><label for="hg-t">Headline (optional — use &lt;em&gt; for the second line)</label><input id="hg-t" value="${esc(cfg.title || '')}" placeholder="Caribbean and African health, <em>connected across continents.</em>"></div></div>
        <div class="panel" style="overflow:auto"><table class="tbl"><thead><tr><th></th><th>Photo</th><th>Role / name / description</th><th>Place / region</th><th>Position</th><th>Credit</th><th></th></tr></thead><tbody id="hg-rows">${people.map(row).join('') || '<tr><td colspan="7">No people yet.</td></tr>'}</tbody></table></div>
        <div class="c-row" style="margin-top:14px;display:flex;gap:8px;flex-wrap:wrap"><button class="btn btn-ghost btn-sm" id="hg-add">+ Add a person</button>${people.length ? '' : '<button class="btn btn-ghost btn-sm" id="hg-seed">Start from the built-in set</button>'}<span style="flex:1"></span><button class="btn btn-primary btn-sm" id="hg-save">Save</button></div>
        <p class="note" style="margin-top:10px">Find a city’s latitude and longitude by searching “&lt;city&gt; coordinates”. Negative latitude is south, negative longitude is west.</p>`;
      v.querySelector('#hg-add').onclick = () => { collect(); people.push({ region: 'europe', credit: 'CAHN' }); render(); };
      const seed = v.querySelector('#hg-seed');
      if (seed) seed.onclick = async () => { people = await builtIn(); render(); };
      v.querySelectorAll('[data-del]').forEach((b) => b.onclick = () => { collect(); people.splice(+b.closest('tr').dataset.i, 1); render(); });
      v.querySelectorAll('[data-up]').forEach((inp) => inp.onchange = async () => {
        const f = inp.files[0]; if (!f || !C.upload) return;
        const url = await C.upload(f, 'globe'); if (!url) return;
        const tr = inp.closest('tr'); tr.querySelector('[data-k=photo]').value = url; tr.querySelector('img').src = url;
      });
      v.querySelector('#hg-save').onclick = async () => {
        collect();
        const bad = people.findIndex((p) => !p.photo || !isFinite(+p.lat) || !isFinite(+p.lng) || p.lat === '' || p.lng === '');
        if (bad >= 0) return toast(`Row ${bad + 1} needs a photo, latitude and longitude`);
        const value = { ...cfg, title: v.querySelector('#hg-t').value.trim() || undefined, people: people.map((p) => ({ ...p, lat: +p.lat, lng: +p.lng, thumb: p.credit === 'Unsplash' && p.thumb ? p.thumb : undefined })) };
        const { error } = await sb.from('settings').upsert({ key: 'hero_globe', value }, { onConflict: 'key' });
        toast(error ? error.message : 'Saved — live on the homepage now');
      };
    };
    const collect = () => {
      v.querySelectorAll('#hg-rows tr[data-i]').forEach((tr) => {
        const p = people[+tr.dataset.i]; if (!p) return;
        tr.querySelectorAll('[data-k]').forEach((inp) => { p[inp.dataset.k] = inp.value.trim(); });
      });
    };
    render();
  };
})();
