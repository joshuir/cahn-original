import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
const j = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...cors, 'Content-Type': 'application/json' } });
const ROLES = ['admin', 'editor', 'viewer'];
Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (req.method !== 'POST') return j({ error: 'POST only' }, 405);
  const url = Deno.env.get('SUPABASE_URL')!;
  const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } });
  const token = (req.headers.get('Authorization') || '').replace(/^Bearer\s+/i, '');
  const { data: u, error: ue } = await admin.auth.getUser(token);
  if (ue || !u?.user) return j({ error: 'Not signed in' }, 401);
  const { data: me } = await admin.from('profiles').select('role').eq('id', u.user.id).maybeSingle();
  if (me?.role !== 'admin') return j({ error: 'Only administrators can manage users' }, 403);
  let body: any = {};
  try { body = await req.json(); } catch { return j({ error: 'Bad JSON' }, 400); }
  const action = body.action || 'create';
  if (action === 'list') {
    const { data, error } = await admin.from('profiles').select('id,email,full_name,role,created_at').order('created_at');
    return error ? j({ error: error.message }, 400) : j({ users: data });
  }
  if (action === 'role') {
    if (!ROLES.includes(body.role)) return j({ error: 'Invalid role' }, 400);
    if (body.id === u.user.id && body.role !== 'admin') return j({ error: 'You cannot remove your own admin role' }, 400);
    const { error } = await admin.from('profiles').update({ role: body.role }).eq('id', body.id);
    return error ? j({ error: error.message }, 400) : j({ ok: true });
  }
  if (action === 'create') {
    const email = String(body.email || '').trim().toLowerCase();
    const password = String(body.password || '');
    const role = ROLES.includes(body.role) ? body.role : 'editor';
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return j({ error: 'Enter a valid email' }, 400);
    if (password.length < 10 || !/[A-Za-z]/.test(password) || !/\d/.test(password)) return j({ error: 'Password must be at least 10 characters with letters and numbers' }, 400);
    const { data, error } = await admin.auth.admin.createUser({ email, password, email_confirm: true, user_metadata: { full_name: body.full_name || '' } });
    if (error) return j({ error: error.message }, 400);
    const id = data.user!.id;
    const { error: pe } = await admin.from('profiles').upsert({ id, email, full_name: body.full_name || null, role }, { onConflict: 'id' });
    if (pe) return j({ error: pe.message }, 400);
    return j({ ok: true, id, email, role });
  }
  return j({ error: 'Unknown action' }, 400);
});
