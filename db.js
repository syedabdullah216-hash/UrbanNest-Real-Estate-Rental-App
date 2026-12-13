// UrbanNest <-> Supabase (Project 17)
const db = supabase.createClient('https://buzfqqphwmjfjswfetjw.supabase.co', 'sb_publishable_gljKOAUoe03f8ennH7Mfmw_NhnJyy39');
const run = async q => { const { data, error } = await q; if (error) { toast(error.message); throw error } return data };
const val = id => $('#' + id).value.trim();
let AREAS = [], F = { city: '', area: '', min: '', max: '', beds: '' }, OP = '', TB = 'areas', EDIT = null;

TYPES.splice(0, TYPES.length, 'House', 'Flat', 'Portion');
PAGES.splice(2, 1, ['list-property', 'List Property'], ['owner', 'Owner'], ['admin', 'Admin'], ['reports', 'Reports']);
P = [];

const toCard = r => ({ id: r.property_id, title: `${r.bedrooms} Bed ${r.type} in ${r.area_name}`, type: r.type, price: r.monthly_rent, beds: r.bedrooms, area: r.size_sqft, city: r.city, addr: r.area_name });

async function load() {
  AREAS = await run(db.from('areas').select('*').order('city').order('area_name'));
  P = (await run(db.from('available_listings').select('*').order('property_id', { ascending: false }))).map(toCard);
  CITIES.splice(0, CITIES.length, ...new Set(AREAS.map(a => a.city)));
  draw();
}

card = p => `<div class="card pc" onclick="go('details',${p.id})"><div class="th">${scene(p, 0)}<button class="heart" onclick="event.stopPropagation();fav(${p.id})">${FAV.includes(p.id) ? '❤️' : '🤍'}</button></div><div class="pad"><div class="price">${money(p.price)}<span class="mu">/month</span></div><b>${esc(p.title)}</b><div class="mu">📍 ${esc(p.addr)}, ${esc(p.city)}<br>🛏 ${p.beds} · 📐 ${p.area} sq ft</div></div></div>`;
const grid = list => list.length ? `<div class="grid">${list.map(card).join('')}</div>` : '<div class="card pad mu">Koi property nahi mili.</div>';
const table = (rows, extra) => rows.length ? `<div style="overflow-x:auto"><table><tr>${Object.keys(rows[0]).map(k => `<th>${k}</th>`).join('')}</tr>${rows.map((r, i) => `<tr>${Object.values(r).map(v => `<td>${esc(v)}</td>`).join('')}${extra ? `<td>${extra(r, i)}</td>` : ''}</tr>`).join('')}</table></div>` : '<p class="mu">No data</p>';
const input = (id, label, type = 'text', v = '') => `<label class="fl">${label}<input id="${id}" type="${type}" value="${esc(v)}"></label>`;
const select = (id, label, opts, v = '') => `<label class="fl">${label}<select id="${id}">${opts.map(([o, t]) => `<option value="${esc(o)}" ${String(o) === String(v) ? 'selected' : ''}>${esc(t)}</option>`).join('')}</select></label>`;

/* HOME + SEARCH */
const oldHome = PG.home;
PG.home = () => oldHome().replace('all 50 sample homes', 'all homes').replace('all 50 homes', 'all homes').replace(/<option>200000[\s\S]*?900000<\/option>/, '<option>30000</option><option>50000</option><option>75000</option><option>100000</option>');
homeSearch = () => { const b = val('hr'); F = { city: val('hc'), area: '', min: '', max: +val('hb') < 900000 ? val('hb') : '', beds: b === 'any' ? '' : b }; go('listings') };

PG.listings = () => {
  if (Q.q) { F.city = Q.q; F.area = ''; Q.q = '' }
  const areas = AREAS.filter(a => !F.city || a.city === F.city);
  return `<div class="lay"><div class="card pad side"><h3>Filters</h3>${select('fc', 'City', [['', 'Any'], ...CITIES.map(c => [c, c])], F.city)}${select('fa', 'Area', [['', 'Any'], ...areas.map(a => [a.area_id, a.area_name + ', ' + a.city])], F.area)}${input('fmin', 'Min rent', 'number', F.min)}${input('fmax', 'Max rent', 'number', F.max)}${select('fb', 'Bedrooms', [['', 'Any'], [1, 1], [2, 2], [3, 3], [4, '4+']], F.beds)}<button class="btn p" onclick="F={city:val('fc'),area:val('fa'),min:val('fmin'),max:val('fmax'),beds:val('fb')};draw()">Search</button></div><div id="res">Loading…</div></div>`;
};
applyF = async () => {
  let q = db.from('available_listings').select('*');
  if (F.city) q = q.eq('city', F.city);
  if (F.area) q = q.eq('area_id', F.area);
  if (F.min) q = q.gte('monthly_rent', F.min);
  if (F.max) q = q.lte('monthly_rent', F.max);
  if (F.beds) q = F.beds === '4' ? q.gte('bedrooms', 4) : q.eq('bedrooms', F.beds);
  const list = (await run(q.order('monthly_rent'))).map(toCard);
  $('#res').innerHTML = grid(Q.saved ? list.filter(p => FAV.includes(p.id)) : list);
};

/* DETAILS + VISIT REQUEST */
PG.details = () => {
  const p = P.find(x => x.id === DID);
  if (!p) return '<div class="card pad">Yeh property available nahi.</div>';
  return `<h2>${esc(p.title)}</h2><div class="two"><div><div class="gal">${scene(p, 0)}</div><p>📍 ${esc(p.addr)}, ${esc(p.city)} · ${p.type} · ${p.beds} bed · ${p.area} sq ft</p><div class="price">${money(p.price)}/month</div></div><div class="card pad"><h3>Request a visit</h3>${input('tn', 'Name')}${input('tp', 'Phone', 'tel')}${input('te', 'Email', 'email')}${input('vd', 'Visit date', 'date')}<button class="btn p" onclick="visit(${p.id})">Send request</button></div></div>`;
};
async function person(tbl, name, phone, email) {
  const old = await run(db.from(tbl).select('*').eq('phone', phone));
  return old[0] || (await run(db.from(tbl).insert({ name, phone, email }).select()))[0];
}
async function visit(id) {
  if (!val('tn') || !val('tp') || !val('vd')) return toast('Name, phone aur date likhein');
  const t = await person('tenants', val('tn'), val('tp'), val('te'));
  await run(db.from('visit_requests').insert({ property_id: id, tenant_id: t.tenant_id, visit_date: val('vd') }));
  toast('Request bhej di gayi');
}

/* OWNER: ADD LISTING */
PG['list-property'] = () => `<h2>List your property</h2><div class="card pad"><div class="fr">${input('on', 'Owner name')}${input('op', 'Phone', 'tel')}${input('oe', 'Email', 'email')}${select('ar', 'Area', AREAS.map(a => [a.area_id, a.area_name + ', ' + a.city]))}${select('ty', 'Type', TYPES.map(t => [t, t]))}${input('bd', 'Bedrooms', 'number')}${input('sz', 'Size (sq ft)', 'number')}${input('rt', 'Monthly rent', 'number')}</div><button class="btn p" onclick="addListing()">Submit</button></div>`;
async function addListing() {
  if (!val('on') || !val('op')) return toast('Name aur phone likhein');
  const o = await person('owners', val('on'), val('op'), val('oe'));
  await run(db.from('properties').insert({ owner_id: o.owner_id, area_id: val('ar'), type: val('ty'), bedrooms: val('bd'), size_sqft: val('sz'), monthly_rent: val('rt') }));
  toast('Listing add ho gayi'); V = 'listings'; await load();
}

/* OWNER: REQUESTS + MARK RENTED */
PG.owner = () => `<h2>Owner panel</h2><div class="card pad">${input('ph', 'Apna phone (demo: 03000000001)', 'tel', OP)}<button class="btn p" onclick="OP=val('ph');mine()">Show</button></div><div id="mine"></div>`;
async function mine() {
  const o = (await run(db.from('owners').select('*').eq('phone', OP)))[0];
  if (!o) return toast('Owner nahi mila');
  const props = await run(db.from('properties').select('property_id,type,monthly_rent,status').eq('owner_id', o.owner_id).order('property_id'));
  const reqs = await run(db.from('visit_requests').select('request_id,property_id,visit_date,status,tenants(name,phone)').in('property_id', props.map(p => p.property_id)).order('visit_date'));
  $('#mine').innerHTML = `<h3>Listings</h3>${table(props, p => p.status === 'Available' ? `<button class="btn sm" onclick="rented(${p.property_id})">Mark rented</button>` : '')}<h3>Visit requests</h3>${table(reqs.map(({ tenants, ...r }) => ({ ...r, tenant: tenants.name, phone: tenants.phone })), r => r.status === 'Pending' ? `<button class="btn sm" onclick="answer(${r.request_id},'Accepted')">Accept</button> <button class="btn sm" onclick="answer(${r.request_id},'Declined')">Decline</button>` : '')}`;
}
async function answer(id, status) { await run(db.from('visit_requests').update({ status }).eq('request_id', id)); mine() }
async function rented(id) { await run(db.rpc('mark_rented', { p_property_id: id })); await load(); mine() }

/* ADMIN: CRUD FOR ALL 5 TABLES */
const T = {
  areas: ['area_id', 'city', 'area_name'],
  owners: ['owner_id', 'name', 'phone', 'email'],
  properties: ['property_id', 'owner_id', 'area_id', 'type', 'bedrooms', 'size_sqft', 'monthly_rent', 'status'],
  tenants: ['tenant_id', 'name', 'phone', 'email'],
  visit_requests: ['request_id', 'property_id', 'tenant_id', 'visit_date', 'status']
};
let ROWS_A = [];
PG.admin = () => `<h2>Admin (CRUD)</h2>${Object.keys(T).map(t => `<button class="btn sm ${t === TB ? 'p' : ''}" onclick="TB='${t}';EDIT=null;draw()">${t}</button> `).join('')}<div class="card pad"><h3>${EDIT ? 'Edit' : 'Add'}</h3><div class="fr">${T[TB].slice(1).map(c => input('c_' + c, c, c === 'visit_date' ? 'date' : 'text', EDIT?.[c] ?? '')).join('')}</div><button class="btn p" onclick="save()">Save</button></div><div id="rows">Loading…</div>`;
async function crud() {
  ROWS_A = await run(db.from(TB).select(T[TB].join(',')).order(T[TB][0]));
  $('#rows').innerHTML = table(ROWS_A, (r, i) => `<button class="btn sm" onclick="EDIT=ROWS_A[${i}];draw();scrollTo(0,0)">Edit</button> <button class="btn sm" onclick="del(${r[T[TB][0]]})">Delete</button>`);
}
async function save() {
  const row = {}; T[TB].slice(1).forEach(c => { if (val('c_' + c)) row[c] = val('c_' + c) });
  await run(EDIT ? db.from(TB).update(row).eq(T[TB][0], EDIT[T[TB][0]]) : db.from(TB).insert(row));
  EDIT = null; toast('Saved'); await load();
}
async function del(id) { await run(db.from(TB).delete().eq(T[TB][0], id)); await load() }

/* REPORTS: 8 QUERIES */
const R = [['q2_avg_rent', '2. Average rent per area and bedrooms'], ['q3_most_requested', '3. Most requested properties'], ['q4_big_owners', '4. Owners with more than 2 listings'], ['q5_no_requests', '5. Properties with no visit requests'], ['q6_acceptance', '6. Acceptance rate per owner'], ['q7_cheapest', '7. Cheapest property per area'], ['q8_this_month', '8. Listings added this month']];
PG.reports = () => `<h2>Reports</h2><div class="card pad"><h3>1. Available properties in a city within rent range</h3><div class="fr">${select('rc', 'City', CITIES.map(c => [c, c]))}${input('r1', 'Min', 'number', 20000)}${input('r2', 'Max', 'number', 80000)}</div><button class="btn p" onclick="q1()">Run</button><div id="o1"></div></div>${R.map(([v, t]) => `<div class="card pad"><h3>${t}</h3><div id="${v}">Loading…</div></div>`).join('')}`;
async function q1() { $('#o1').innerHTML = table(await run(db.rpc('search_properties', { p_city: val('rc'), p_min: val('r1'), p_max: val('r2') }))) }
const reports = () => R.forEach(async ([v]) => { const d = await run(db.from(v).select('*')); $('#' + v).innerHTML = table(d) });

draw = () => {
  navDraw(); $('#app').innerHTML = `<div class="wrap">${PG[V]()}</div><footer>© UrbanNest · Zulqarnain, Abdullah, Shahroz</footer>`;
  if (V === 'listings') applyF(); if (V === 'admin') crud(); if (V === 'reports') reports();
};
draw(); load();
