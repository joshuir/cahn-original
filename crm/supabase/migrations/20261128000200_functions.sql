-- CAHN CRM · PL/pgSQL functions (RPCs, triggers, scheduler)
-- Exported from Supabase project bqeaazdsuykkhclpmnbm on 2026-11-28 (schema only, no data).
set check_function_bodies = off;
set search_path = public, extensions;

CREATE OR REPLACE FUNCTION public.admin_apply_retention()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not public.is_admin() then raise exception 'Administrators only' using errcode = '42501'; end if;
  return private.apply_retention();
end $function$
;

CREATE OR REPLACE FUNCTION public.admin_backup_now(lbl text DEFAULT 'Manual backup'::text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not public.is_admin() then raise exception 'not authorised' using errcode = '42501'; end if;
  return private.snapshot(coalesce(nullif(lbl, ''), 'Manual backup'));
end $function$
;

CREATE OR REPLACE FUNCTION public.admin_event_performance(p_from timestamp with time zone DEFAULT (now() - '400 days'::interval), p_to timestamp with time zone DEFAULT (now() + '400 days'::interval))
 RETURNS TABLE(event_id uuid, slug text, title text, starts_at timestamp with time zone, category text, status text, is_flagship boolean, registrations bigint, attended bigint, waitlist bigint, online_revenue_minor bigint, reported_revenue_minor bigint, total_revenue_minor bigint, revenue_target_minor bigint, page_views bigint, register_clicks bigint, attendance_reported integer, capacity integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not public.is_admin() then raise exception 'not allowed'; end if;
  return query
  select e.id, e.slug, e.title, e.starts_at, e.category, e.status, e.is_flagship,
    coalesce(r.regs,0), coalesce(r.att,0), coalesce(r.wl,0), coalesce(r.rev,0),
    coalesce(e.revenue_reported_minor,0),
    coalesce(r.rev,0) + coalesce(e.revenue_reported_minor,0),
    e.revenue_target_minor,
    coalesce(pv.n,0), coalesce(we.n,0), e.attendance_reported, e.capacity
  from public.events e
  left join lateral (
    select sum(quantity) filter (where status in ('registered','attended')) regs,
           sum(quantity) filter (where status = 'attended' or attended_at is not null) att,
           sum(quantity) filter (where status = 'waitlist') wl,
           sum(amount_minor) filter (where payment_status in ('paid','succeeded','complete','completed')) rev
    from public.event_registrations x where x.event_id = e.id) r on true
  left join lateral (select count(*) n from public.page_views p where p.event_id = e.id or p.path in ('events/' || e.slug, '/events/' || e.slug)) pv on true
  left join lateral (select count(*) n from public.web_events w where w.event_id = e.id and w.kind = 'registration_start') we on true
  where e.starts_at between p_from and p_to and e.status <> 'archived'
  order by e.starts_at desc;
end $function$
;

CREATE OR REPLACE FUNCTION public.admin_live_summary()
 RETURNS TABLE(hh_subscribers bigint, hh_new_7d bigint, registrations_24h bigint, register_clicks_24h bigint, social_24h bigint, page_views_24h bigint, updated_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not public.is_admin() then raise exception 'not allowed'; end if;
  return query select
    (select count(*) from public.subscribers where health_hour and coalesce(status,'active') not in ('unsubscribed','bounced')),
    (select count(*) from public.subscribers where health_hour and created_at > now() - interval '7 days'),
    (select coalesce(sum(quantity),0)::bigint from public.event_registrations where coalesce(registered_at, created_at) > now() - interval '24 hours'),
    (select count(*) from public.web_events where kind = 'registration_start' and at > now() - interval '24 hours'),
    (select count(*) from public.web_events where kind in ('social_click','social_visit','share') and at > now() - interval '24 hours'),
    (select count(*) from public.page_views where at > now() - interval '24 hours'),
    now();
end $function$
;

CREATE OR REPLACE FUNCTION public.admin_live_tracker(p_days_back integer DEFAULT 60)
 RETURNS TABLE(event_id uuid, slug text, title text, topic text, starts_at timestamp with time zone, is_health_hour boolean, is_flagship boolean, status text, registrations bigint, attended bigint, waitlist bigint, capacity integer, attendance_reported integer, register_clicks bigint, page_views bigint, social_clicks bigint, shares bigint, video_plays bigint, last_activity timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not public.is_admin() then raise exception 'not allowed'; end if;
  return query
  select e.id, e.slug, e.title, e.topic, e.starts_at,
    (s.slug = 'health-hour' or e.category = 'Health Hour') is true, coalesce(e.is_flagship,false), e.status,
    coalesce(r.regs,0), coalesce(r.att,0), coalesce(r.wl,0), e.capacity, e.attendance_reported,
    coalesce(w.reg,0), coalesce(pv.n,0), coalesce(w.soc,0), coalesce(w.sh,0), coalesce(w.vid,0),
    greatest(r.last, w.last, pv.last)
  from public.events e
  left join public.event_series s on s.id = e.series_id
  left join lateral (
    select sum(x.quantity) filter (where x.status in ('registered','attended','approved','confirmed')) regs,
           sum(x.quantity) filter (where x.status = 'attended' or x.attended_at is not null) att,
           sum(x.quantity) filter (where x.status = 'waitlist') wl,
           max(greatest(x.registered_at, x.attended_at, x.created_at)) last
    from public.event_registrations x where x.event_id = e.id) r on true
  left join lateral (
    select count(*) filter (where q.kind = 'registration_start') reg,
           count(*) filter (where q.kind = 'social_click') soc,
           count(*) filter (where q.kind = 'share') sh,
           count(*) filter (where q.kind = 'video_play') vid,
           max(q.at) last
    from public.web_events q
    where q.event_id = e.id or q.path in ('/events/' || e.slug, 'events/' || e.slug)) w on true
  left join lateral (select count(*) n, max(p.at) last from public.page_views p where p.event_id = e.id or p.path in ('events/' || e.slug, '/events/' || e.slug)) pv on true
  where e.starts_at >= now() - make_interval(days => greatest(0, least(p_days_back, 730))) and e.status <> 'archived'
  order by e.starts_at;
end $function$
;

CREATE OR REPLACE FUNCTION public.admin_run_scheduler()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not public.is_editor() then raise exception 'not authorised' using errcode = '42501'; end if;
  return private.run_scheduler();
end $function$
;

CREATE OR REPLACE FUNCTION public.admin_social_performance(p_days integer DEFAULT 90)
 RETURNS TABLE(platform text, section text, clicks bigint, visits bigint, shares bigint, last_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not public.is_admin() then raise exception 'not allowed'; end if;
  return query
  select split_part(w.label, ':', 2) as platform,
         case when w.path like '/events/health-hour%' then 'Health Hour'
              when w.path like '/events%' then 'Events' else 'Other pages' end as section,
         count(*) filter (where w.kind = 'social_click'),
         count(*) filter (where w.kind = 'social_visit'),
         count(*) filter (where w.kind = 'share'),
         max(w.at)
  from public.web_events w
  where w.at >= now() - make_interval(days => greatest(1, least(p_days, 730)))
    and w.kind in ('social_click','social_visit','share') and w.label like 'social:%'
  group by 1, 2 order by 3 desc, 4 desc;
end $function$
;

CREATE OR REPLACE FUNCTION private.apply_import_map()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private'
AS $function$
declare r record;
begin
  for r in select * from private.import_map loop
    update pages set hero = replace(hero::text, r.src, r.dst)::jsonb where hero::text like '%'||r.src||'%';
    update pages set details = replace(details::text, r.src, r.dst)::jsonb where details::text like '%'||r.src||'%';
    update pages set blocks = replace(blocks::text, r.src, r.dst)::jsonb where blocks::text like '%'||r.src||'%';
    update pages set image = r.dst where image = r.src;
    update pages set body = replace(body, r.src, r.dst) where body like '%'||r.src||'%';
    update events set image = r.dst where image = r.src;
    update events set flyer = r.dst where flyer = r.src;
    update gallery set image = r.dst where image = r.src;
    update cards set image = r.dst where image = r.src;
    update resources set url = r.dst where url = r.src;
    update resources set cover = r.dst where cover = r.src;
    update people set photo = r.dst where photo = r.src;
    update partners set logo = r.dst where logo = r.src;
  end loop;
end $function$
;

CREATE OR REPLACE FUNCTION private.apply_retention()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare r jsonb; n1 int := 0; n2 int := 0; n3 int := 0; n4 int := 0;
begin
  select value into r from public.settings where key = 'retention';
  if r is null or coalesce((r->>'enabled')::boolean, false) = false then return '{"skipped":true}'; end if;
  delete from public.enquiries where status = 'closed' and created_at < now() - make_interval(months => greatest(6, (r->>'enquiries_months')::int)); get diagnostics n1 = row_count;
  delete from public.subscribers where status in ('unsubscribed','bounced') and updated_at < now() - make_interval(months => greatest(1, (r->>'unsubscribed_months')::int)); get diagnostics n2 = row_count;
  delete from public.auth_events where at < now() - make_interval(months => greatest(3, (r->>'auth_events_months')::int)); get diagnostics n3 = row_count;
  delete from public.audit_log where at < now() - make_interval(months => greatest(12, (r->>'audit_months')::int)); get diagnostics n4 = row_count;
  insert into public.audit_log(action, entity, entity_id, detail) values ('delete', 'retention', 'nightly', jsonb_build_object('title', format('Retention: %s enquiries, %s subscribers, %s sign-in events, %s log entries removed', n1, n2, n3, n4)));
  return jsonb_build_object('enquiries', n1, 'subscribers', n2, 'auth_events', n3, 'audit_log', n4);
end $function$
;

CREATE OR REPLACE FUNCTION private.audit()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare rid text;
begin
  rid := coalesce(
    case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end ->> 'id',
    case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end ->> 'key');
  insert into public.audit_log(actor, actor_email, action, entity, entity_id, detail)
  values (
    auth.uid(),
    (select email from public.profiles where id = auth.uid()),
    lower(tg_op), tg_table_name, rid,
    case when tg_op = 'DELETE' then null
         else jsonb_build_object('title', coalesce(to_jsonb(new)->>'title', to_jsonb(new)->>'label', to_jsonb(new)->>'name', to_jsonb(new)->>'question'),
                                 'status', to_jsonb(new)->>'status') end);
  return coalesce(new, old);
end $function$
;

CREATE OR REPLACE FUNCTION private.check_secret(p_key text, p_value text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if p_value is null or length(p_value) < 24 or not exists (
    select 1 from private.secrets where key = p_key and value = p_value
  ) then
    raise exception 'not authorised' using errcode = '42501';
  end if;
end $function$
;

CREATE OR REPLACE FUNCTION public.crm_link_contact()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_email text; v_name text;
begin
  if new.contact_id is not null then return new; end if;
  if tg_table_name = 'donations' then
    v_email := new.donor_email; v_name := new.donor_name;
  else
    v_email := new.email;       v_name := new.name;
  end if;
  new.contact_id := public.crm_resolve_contact(v_email, v_name, tg_argv[0]);
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.crm_log_capture()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_subject text; v_body text; v_kind text := tg_argv[0];
begin
  if new.contact_id is null then return new; end if;

  if tg_table_name = 'enquiries' then
    v_subject := coalesce(nullif(new.topic,''), 'Enquiry');
    v_body    := new.message;
  elsif tg_table_name = 'subscribers' then
    v_subject := case when new.health_hour and new.newsletter then 'Newsletter and Health Hour'
                      when new.health_hour then 'Health Hour'
                      else 'Newsletter' end;
    v_body    := new.consent_text;
  elsif tg_table_name = 'donations' then
    v_subject := to_char(new.amount_minor / 100.0, 'FM999G999D00') || ' ' || new.currency
                 || case when new.frequency <> 'one-off' then ' (' || new.frequency || ')' else '' end;
    v_body    := null;
  elsif tg_table_name = 'hh_questions' then
    v_subject := coalesce(nullif(new.topic,''), 'Health Hour question');
    v_body    := new.question;
  end if;

  insert into public.activities (contact_id, kind, subject, body, meta)
  values (new.contact_id, v_kind, v_subject, v_body,
          jsonb_build_object('table', tg_table_name, 'row', new.id));

  update public.contacts set last_seen_at = now(), updated_at = now()
   where id = new.contact_id;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.crm_log_registration()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_title text;
begin
  select title into v_title from public.events where id = new.event_id;
  if tg_op = 'INSERT' then
    insert into public.activities (contact_id, kind, subject, occurred_at, meta)
    values (new.contact_id, 'event_registered', v_title, new.registered_at,
            jsonb_build_object('table','event_registrations','row',new.id,'event',new.event_id));
  elsif new.status = 'attended' and old.status is distinct from 'attended' then
    insert into public.activities (contact_id, kind, subject, occurred_at, meta)
    values (new.contact_id, 'event_attended', v_title, coalesce(new.attended_at, now()),
            jsonb_build_object('table','event_registrations','row',new.id,'event',new.event_id));
  end if;
  update public.contacts set last_seen_at = now() where id = new.contact_id;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.crm_log_stage_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_from text; v_to text;
begin
  if new.stage_id is distinct from old.stage_id then
    select name into v_from from public.pipeline_stages where id = old.stage_id;
    select name into v_to   from public.pipeline_stages where id = new.stage_id;
    new.stage_entered_at := now();
    insert into public.activities (contact_id, lead_id, actor, kind, subject, meta)
    values (new.contact_id, new.id, auth.uid(), 'stage_changed',
            coalesce(v_from,'—') || ' → ' || coalesce(v_to,'—'),
            jsonb_build_object('from', old.stage_id, 'to', new.stage_id));
  end if;
  if new.status is distinct from old.status and new.status in ('won','lost') then
    new.closed_at := coalesce(new.closed_at, now());
  end if;
  new.updated_at := now();
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.crm_register_for_event(p_event_id uuid, p_name text, p_email text, p_answers jsonb DEFAULT '{}'::jsonb, p_source text DEFAULT 'website'::text, p_ticket uuid DEFAULT NULL::uuid, p_qty integer DEFAULT 1, p_code text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_contact uuid; v_mode text; v_cap int; v_taken int; v_status text;
        v_key text; q jsonb; t public.ticket_types%rowtype; v_reg uuid; v_code uuid;
begin
  select registration_mode, capacity into v_mode, v_cap
    from public.events where id = p_event_id and status = 'published';
  if v_mode is null then raise exception 'unknown event'; end if;
  if v_mode <> 'onsite' then raise exception 'registration not open here'; end if;

  v_key := lower(btrim(coalesce(p_email,'')));
  if v_key = '' or position('@' in v_key) < 2 then raise exception 'email required'; end if;
  if not private.rate_ok('register', v_key, 10, interval '1 hour') then
    return jsonb_build_object('ok', false, 'reason', 'Too many attempts, try again later');
  end if;

  if p_ticket is not null then
    q := public.quote_registration(p_ticket, p_qty, p_code);
    if not (q->>'ok')::boolean then
      return jsonb_build_object('ok', false, 'reason', q->>'reason');
    end if;
    select * into t from public.ticket_types where id = p_ticket;
    v_code := nullif(public.discount_for(p_code, p_event_id,
                (q->>'gross_minor')::bigint, p_qty)->>'code_id','')::uuid;
  else
    q := jsonb_build_object('gross_minor',0,'discount_minor',0,'total_minor',0,'currency','GBP');
  end if;

  v_contact := public.crm_resolve_contact(p_email, p_name, p_source);
  if v_contact is null then return jsonb_build_object('ok', false, 'reason', 'Invalid email'); end if;

  -- Event-level capacity still applies on top of any ticket capacity.
  v_status := 'registered';
  if v_cap is not null then
    select coalesce(sum(quantity),0) into v_taken from public.event_registrations
     where event_id = p_event_id and status in ('registered','attended');
    if v_taken + p_qty > v_cap then v_status := 'waitlist'; end if;
  end if;
  if t.requires_approval then v_status := 'waitlist'; end if;

  insert into public.event_registrations (
      event_id, contact_id, status, answers, source, ticket_type_id, quantity,
      gross_minor, discount_minor, amount_minor, currency, discount_code_id,
      payment_status, payment_mode)
  values (p_event_id, v_contact, v_status, coalesce(p_answers,'{}'::jsonb), p_source,
      p_ticket, greatest(p_qty,1),
      (q->>'gross_minor')::bigint, (q->>'discount_minor')::bigint,
      (q->>'total_minor')::bigint, coalesce(q->>'currency','GBP'), v_code,
      case when (q->>'total_minor')::bigint > 0 then 'pending' else 'none' end, 'demo')
  on conflict (event_id, contact_id) do update
    set status = case when public.event_registrations.status = 'cancelled'
                      then excluded.status else public.event_registrations.status end
  returning id into v_reg;

  if v_code is not null then
    update public.discount_codes set used_count = used_count + 1 where id = v_code;
  end if;

  perform public.track_event('registration_complete', null, null, null, p_event_id,
                             (q->>'total_minor')::bigint);

  return jsonb_build_object('ok', true, 'status', v_status, 'registration', v_reg,
    'total_minor', (q->>'total_minor')::bigint, 'currency', coalesce(q->>'currency','GBP'),
    'payment_required', (q->>'total_minor')::bigint > 0);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.crm_resolve_contact(p_email text, p_name text DEFAULT NULL::text, p_source text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_id uuid; v_key text;
begin
  v_key := lower(btrim(coalesce(p_email,'')));
  if v_key = '' or position('@' in v_key) < 2 then return null; end if;

  insert into public.contacts (email, name, first_source)
  values (btrim(p_email), nullif(btrim(coalesce(p_name,'')),''), p_source)
  on conflict (email_key) do update
    set name         = coalesce(public.contacts.name, excluded.name),
        last_seen_at = now(),
        updated_at   = now()
  returning id into v_id;

  return v_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.crm_submit_interest(p_kind text, p_name text, p_email text, p_message text DEFAULT NULL::text, p_phone text DEFAULT NULL::text, p_organisation text DEFAULT NULL::text, p_source text DEFAULT 'website'::text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_contact uuid; v_pipeline uuid; v_stage uuid; v_key text;
begin
  if p_kind is null or p_kind <> all (array['partnership','volunteer','donor','funder','service','media'])
    then raise exception 'unknown interest'; end if;

  v_key := lower(btrim(coalesce(p_email,'')));
  if v_key = '' or position('@' in v_key) < 2 then raise exception 'email required'; end if;
  if not private.rate_ok('interest', v_key, 5, interval '1 hour') then return false; end if;

  v_contact := public.crm_resolve_contact(p_email, p_name, p_source);
  if v_contact is null then return false; end if;

  if p_phone is not null and btrim(p_phone) <> '' then
    update public.contacts set phone = coalesce(phone, btrim(p_phone)) where id = v_contact;
  end if;

  select p.id into v_pipeline from public.pipelines p
   where p.kind = p_kind and p.is_default order by p.sort limit 1;
  select s.id into v_stage from public.pipeline_stages s
   where s.pipeline_id = v_pipeline order by s.sort limit 1;

  insert into public.leads (contact_id, kind, pipeline_id, stage_id, title, detail,
                            source, source_detail)
  values (v_contact, p_kind, v_pipeline, v_stage,
          coalesce(nullif(btrim(coalesce(p_organisation,'')),''), nullif(btrim(coalesce(p_name,'')),''), 'Enquiry'),
          p_message, p_source, p_organisation);

  insert into public.activities (contact_id, kind, subject, body, meta)
  values (v_contact, 'form_submitted', initcap(p_kind) || ' interest', p_message,
          jsonb_build_object('source', p_source, 'kind', p_kind));

  return true;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.discount_for(p_code text, p_event uuid, p_gross bigint, p_qty integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare d public.discount_codes%rowtype; v_off bigint;
begin
  if coalesce(btrim(p_code), '') = '' then
    return jsonb_build_object('ok', false, 'discount_minor', 0, 'reason', 'none');
  end if;
  select * into d from public.discount_codes
   where code_key = upper(btrim(p_code)) limit 1;
  if not found or not d.active then
    return jsonb_build_object('ok', false, 'discount_minor', 0, 'reason', 'That code was not recognised');
  end if;
  if d.event_id is not null and d.event_id <> p_event then
    return jsonb_build_object('ok', false, 'discount_minor', 0, 'reason', 'That code is not valid for this event');
  end if;
  if d.starts_at is not null and now() < d.starts_at then
    return jsonb_build_object('ok', false, 'discount_minor', 0, 'reason', 'That code is not active yet');
  end if;
  if d.ends_at is not null and now() > d.ends_at then
    return jsonb_build_object('ok', false, 'discount_minor', 0, 'reason', 'That code has expired');
  end if;
  if d.max_uses is not null and d.used_count >= d.max_uses then
    return jsonb_build_object('ok', false, 'discount_minor', 0, 'reason', 'That code has been fully used');
  end if;
  if p_qty < d.min_tickets then
    return jsonb_build_object('ok', false, 'discount_minor', 0,
      'reason', 'That code needs at least ' || d.min_tickets || ' tickets');
  end if;

  v_off := case when d.kind = 'percent' then floor(p_gross * d.value / 100.0)::bigint
                else least(d.value::bigint, p_gross) end;
  return jsonb_build_object('ok', true, 'discount_minor', greatest(v_off, 0),
    'code_id', d.id, 'kind', d.kind, 'reason', 'Applied');
end;
$function$
;

CREATE OR REPLACE FUNCTION private.event_defaults()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if new.ends_at is null then new.ends_at := new.starts_at + interval '2 hours'; end if;
  if new.ends_at < new.starts_at then new.ends_at := new.starts_at + interval '2 hours'; end if;
  return new;
end $function$
;

CREATE OR REPLACE FUNCTION private.events_carry_forward()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare src public.events%rowtype; v_series text;
begin
  if new.rolled_from is not null then
    select * into src from public.events where id = new.rolled_from;
    if found then
      new.hosts := case when coalesce(jsonb_array_length(new.hosts),0) = 0 then src.hosts else new.hosts end;
      new.banner := coalesce(new.banner, src.banner);
      new.promo := case when coalesce(jsonb_array_length(new.promo),0) = 0 then src.promo else new.promo end;
      new.learn_more_url := coalesce(new.learn_more_url, src.learn_more_url);
      new.contact_email := coalesce(new.contact_email, src.contact_email);
      new.category_id := coalesce(new.category_id, src.category_id);
      new.registration_mode := coalesce(src.registration_mode, new.registration_mode);
      new.revenue_target_minor := coalesce(new.revenue_target_minor, src.revenue_target_minor);
    end if;
  end if;
  if new.series_id is not null then
    select slug into v_series from public.event_series where id = new.series_id;
    if v_series = 'health-hour' then
      new.contact_email := coalesce(new.contact_email, 'healthhour@cahn.org.uk');
      new.learn_more_url := coalesce(new.learn_more_url, '/events/health-hour');
    end if;
  end if;
  new.contact_email := coalesce(new.contact_email, 'events@cahn.org.uk');
  return new;
end $function$
;

CREATE OR REPLACE FUNCTION private.form_rate_limit()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare per_email int; total int; tbl text := tg_table_name;
begin
  if coalesce(auth.jwt()->>'role','anon') = 'service_role' then return new; end if;
  execute format('select count(*) filter (where lower(email) = lower($1)), count(*) from public.%I where created_at > now() - interval ''10 minutes''', tbl)
    into per_email, total using new.email;
  if per_email >= 3 then raise exception 'Too many submissions from this email address. Please try again in a few minutes.' using errcode = 'P0001'; end if;
  if total >= 60 then raise exception 'We are receiving a lot of submissions right now. Please try again shortly.' using errcode = 'P0001'; end if;
  return new;
end $function$
;

CREATE OR REPLACE FUNCTION private.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  insert into public.profiles(id, email, full_name, role)
  values (new.id, new.email, coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email,'@',1)), 'viewer')
  on conflict (id) do nothing;
  return new;
end $function$
;

CREATE OR REPLACE FUNCTION private.health_hour_tick()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare site text; secret text;
begin
  if not exists (
    select 1 from public.events e join public.event_series s on s.id = e.series_id and s.slug = 'health-hour' and s.active
     where e.status = 'published' and e.starts_at > now() and e.starts_at <= now() + interval '30 minutes'
       and not exists (select 1 from public.dispatches d where d.event_id = e.id and d.channel = 'health_hour_link')
  ) then return; end if;
  select value into site from private.config where key = 'site_url';
  select value into secret from private.secrets where key = 'cron';
  if site is null or secret is null then return; end if;
  perform net.http_post(
    url := site || '/api/cron/health-hour',
    headers := jsonb_build_object('Authorization', 'Bearer ' || secret, 'Content-Type', 'application/json'),
    body := '{}'::jsonb,
    timeout_milliseconds := 55000
  );
end $function$
;

CREATE OR REPLACE FUNCTION private.import_media_tick()
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private'
AS $function$
declare j record; e jsonb; pending int; nid bigint; batch jsonb;
begin
  for j in select ij.id, r.content, r.status_code from private.import_jobs ij join net._http_response r on r.id = ij.id where not ij.done loop
    if j.status_code = 200 then
      for e in select * from jsonb_array_elements(j.content::jsonb) loop
        if e ? 'public' then insert into private.import_map values (e->>'url', e->>'public') on conflict (src) do update set dst = excluded.dst;
        elsif e->>'error' not like 'fetch 429%' then insert into private.import_failed values (e->>'url', e->>'error') on conflict do nothing; end if;
      end loop;
    end if;
    update private.import_jobs set done = true where id = j.id;
  end loop;
  update private.import_jobs set done = true where not done and created_at < now() - interval '5 minutes';
  perform private.apply_import_map();
  select count(*) into pending from private.import_jobs where not done;
  if pending > 0 then return 'waiting'; end if;
  select jsonb_agg(jsonb_build_object('url', x)) into batch from (
    select u x from private.cahn_urls() u where u not in (select url from private.import_failed) and u not in (select src from private.import_map) limit 8) q;
  if batch is null then perform cron.unschedule('cahn-import-media'); return 'done'; end if;
  select net.http_post(url := 'https://bqeaazdsuykkhclpmnbm.supabase.co/functions/v1/import-media',
    headers := jsonb_build_object('Content-Type','application/json','x-import-token',(select token from public.import_tokens limit 1)),
    body := jsonb_build_object('items', batch), timeout_milliseconds := 150000) into nid;
  insert into private.import_jobs(id) values (nid);
  return 'sent ' || jsonb_array_length(batch);
end $function$
;

CREATE OR REPLACE FUNCTION private.nth_weekday(p_year integer, p_month integer, p_weekday integer, p_nth integer)
 RETURNS date
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
declare first date := make_date(p_year, p_month, 1); d date;
begin
  if p_nth = -1 then
    d := (first + interval '1 month' - interval '1 day')::date;
    while extract(dow from d) <> p_weekday loop d := d - 1; end loop;
    return d;
  end if;
  d := first;
  while extract(dow from d) <> p_weekday loop d := d + 1; end loop;
  return d + (p_nth - 1) * 7;
end $function$
;

CREATE OR REPLACE FUNCTION public.publish_due_occurrences(p_dry boolean DEFAULT false)
 RETURNS TABLE(o_series text, o_slug text, o_starts timestamp with time zone, o_was text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  return query
  with due as (
    select e.id, s.slug as series, e.slug, e.starts_at, e.status
    from events e join event_series s on s.id = e.series_id
    where s.active and s.auto_rollover and s.recurrence = 'weekly'
      and e.status in ('draft','review')
      and e.starts_at > now()
      and e.occurrence_key ~ '^\d{4}-\d{2}-\d{2}$'
      and coalesce(array_length(e.needs_review,1),0) = 0
  ), upd as (
    update events e set status='published', updated_at=now()
    from due where e.id = due.id and not p_dry
    returning e.id
  )
  select due.series, due.slug, due.starts_at, due.status
  from due
  where p_dry or exists (select 1 from upd where upd.id = due.id)
  order by due.starts_at;
end $function$
;

CREATE OR REPLACE FUNCTION public.quote_registration(p_ticket uuid, p_qty integer DEFAULT 1, p_code text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare t public.ticket_types%rowtype; v_gross bigint; v_d jsonb; v_left int;
begin
  select * into t from public.ticket_types where id = p_ticket and active;
  if not found then return jsonb_build_object('ok', false, 'reason', 'Ticket not available'); end if;
  if p_qty < t.min_per_order or p_qty > t.max_per_order then
    return jsonb_build_object('ok', false, 'reason',
      'Choose between ' || t.min_per_order || ' and ' || t.max_per_order || ' tickets');
  end if;
  if t.sale_starts_at is not null and now() < t.sale_starts_at then
    return jsonb_build_object('ok', false, 'reason', 'Not on sale yet');
  end if;
  if t.sale_ends_at is not null and now() > t.sale_ends_at then
    return jsonb_build_object('ok', false, 'reason', 'Sales have closed');
  end if;

  v_left := case when t.capacity is null then null
                 else t.capacity - public.ticket_taken(t.id) end;
  if v_left is not null and v_left < p_qty then
    return jsonb_build_object('ok', false, 'reason',
      case when v_left <= 0 then 'Sold out' else 'Only ' || v_left || ' left' end,
      'remaining', v_left);
  end if;

  v_gross := t.price_minor * p_qty;
  v_d := public.discount_for(p_code, t.event_id, v_gross, p_qty);

  return jsonb_build_object(
    'ok', true, 'currency', t.currency, 'quantity', p_qty,
    'gross_minor', v_gross,
    'discount_minor', (v_d->>'discount_minor')::bigint,
    'total_minor', v_gross - (v_d->>'discount_minor')::bigint,
    'code_ok', (v_d->>'ok')::boolean, 'code_reason', v_d->>'reason',
    'remaining', v_left, 'free', (v_gross - (v_d->>'discount_minor')::bigint) = 0);
end;
$function$
;

CREATE OR REPLACE FUNCTION private.rate_ok(p_bucket text, p_key text, p_limit integer, p_window interval)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare n int;
begin
  delete from private.rate_hits where at < now() - interval '1 day';
  select count(*) into n from private.rate_hits
   where bucket = p_bucket and key = p_key and at > now() - p_window;
  if n >= p_limit then return false; end if;
  insert into private.rate_hits (bucket, key) values (p_bucket, p_key);
  return true;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.restore_version(vid bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v public.content_versions; keycol text; cols text; n int;
begin
  select * into v from public.content_versions where id = vid;
  if v.id is null then raise exception 'version not found'; end if;
  if not public.can_edit(v.tbl) then raise exception 'not authorised' using errcode = '42501'; end if;
  keycol := case when v.tbl = 'settings' then 'key' else 'id' end;
  select string_agg(format('%I', column_name), ',') into cols from information_schema.columns
    where table_schema = 'public' and table_name = v.tbl and column_name <> keycol and column_name <> 'updated_at' and is_generated = 'NEVER';
  execute format('update public.%I t set (%s) = (select %s from jsonb_populate_record(null::public.%I, $1)) where t.%I::text = $2', v.tbl, cols, cols, v.tbl, keycol)
    using v.data, v.row_id;
  get diagnostics n = row_count;
  if n = 0 then
    execute format('insert into public.%I select * from jsonb_populate_record(null::public.%I, $1)', v.tbl, v.tbl) using v.data;
  end if;
  return jsonb_build_object('restored', v.tbl, 'row', v.row_id, 'from', v.at);
end $function$
;

CREATE OR REPLACE FUNCTION public.roll_events(p_dry boolean DEFAULT false)
 RETURNS TABLE(o_series text, o_action text, o_occurrence text, o_starts timestamp with time zone, o_status text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  s record; v_tz constant text := 'Europe/London'; v_now timestamptz := now();
  v_weekday int; v_time time; v_dur int; v_horizon date; v_d date;
  v_start timestamptz; v_key text; v_last record; v_next timestamptz;
  v_year text; v_slug text;
begin
  for s in select * from event_series where active and auto_rollover order by slug loop

    if s.recurrence = 'weekly' then
      v_weekday := coalesce((s.rule->>'weekday')::int, 6);
      v_time    := coalesce((s.rule->>'time')::time, '11:00');
      v_dur     := coalesce((s.rule->>'duration_minutes')::int, 60);
      v_horizon := (v_now at time zone v_tz)::date + (coalesce(s.lead_weeks,2) * 7);
      v_d       := (v_now at time zone v_tz)::date;
      v_d := v_d + ((v_weekday - extract(dow from v_d)::int + 7) % 7);
      while v_d <= v_horizon loop
        v_key := to_char(v_d, 'YYYY-MM-DD');
        -- identity is the day it runs, not only the key it was filed under
        if not exists (
          select 1 from events e
          where e.series_id = s.id
            and (e.occurrence_key = v_key
                 or (e.starts_at at time zone v_tz)::date = v_d)
        ) then
          v_start := (v_d + v_time) at time zone v_tz;
          if not p_dry then
            insert into events (slug, title, summary, body, image, category,
                                starts_at, ends_at, series_id, occurrence_key,
                                is_flagship, status, online_url, calendar_sync)
            values (cahn_slugify(s.slug) || '-' || v_key,
                    coalesce(s.template->>'title', s.title),
                    s.template->>'summary', s.template->>'body',
                    s.template->>'image', s.template->>'category',
                    v_start, v_start + make_interval(mins => v_dur),
                    s.id, v_key, s.is_flagship, 'published', s.zoom_url, true);
          end if;
          o_series := s.slug; o_action := 'created'; o_occurrence := v_key;
          o_starts := v_start; o_status := 'published'; return next;
        end if;
        v_d := v_d + 7;
      end loop;

    elsif s.recurrence = 'annual' then
      if exists (select 1 from events e
                 where e.series_id = s.id
                   and e.starts_at > v_now + make_interval(weeks => coalesce(s.lead_weeks,8)))
      then continue; end if;

      select * into v_last from events e
       where e.series_id = s.id order by e.starts_at desc limit 1;
      if v_last is null then continue; end if;

      v_next := ((v_last.starts_at at time zone v_tz) + interval '1 year') at time zone v_tz;
      v_year := to_char(v_next at time zone v_tz, 'YYYY');
      if exists (select 1 from events e
                 where e.series_id = s.id
                   and (e.occurrence_key = v_year
                        or to_char(e.starts_at at time zone v_tz,'YYYY') = v_year))
      then continue; end if;

      v_slug := cahn_slugify(coalesce(v_last.title, s.title));
      v_slug := regexp_replace(v_slug, '-?\d{4}$', '') || '-' || v_year;

      if not p_dry then
        insert into events (slug, title, summary, body, topic, venue, address,
                            online_url, image, flyer, category, starts_at, ends_at,
                            all_day, series_id, occurrence_key, is_flagship,
                            speakers, faqs, resources, ticket_label, calendar_sync,
                            rolled_from, needs_review, status)
        values (v_slug, v_last.title, v_last.summary, v_last.body, v_last.topic,
                v_last.venue, v_last.address, v_last.online_url, v_last.image,
                v_last.flyer, v_last.category, v_next,
                case when v_last.ends_at is null then null
                     else v_next + (v_last.ends_at - v_last.starts_at) end,
                v_last.all_day, s.id, v_year, s.is_flagship,
                v_last.speakers, v_last.faqs, v_last.resources,
                v_last.ticket_label, v_last.calendar_sync, v_last.id,
                array['date','venue','registration_url','flyer','speakers'],
                'review');
      end if;
      o_series := s.slug; o_action := 'created'; o_occurrence := v_year;
      o_starts := v_next; o_status := 'review'; return next;
    end if;
  end loop;
end $function$
;

CREATE OR REPLACE FUNCTION private.run_scheduler()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  s record; d date; i int; created int := 0; rolled int := 0; ts timestamptz; key text; yr int;
  tmpl jsonb; last_ev record; target date; dur int;
begin
  -- weekly / monthly series: keep the next lead_weeks of sessions published
  for s in select * from public.event_series where active and recurrence in ('weekly','monthly') loop
    tmpl := s.template; dur := coalesce((s.rule->>'duration_minutes')::int, 60);
    for i in 0 .. greatest(s.lead_weeks, 1) * 7 loop
      d := (now() at time zone 'Europe/London')::date + i;
      if extract(dow from d) <> (s.rule->>'weekday')::int then continue; end if;
      if s.recurrence = 'monthly' and d <> private.nth_weekday(extract(year from d)::int, extract(month from d)::int,
                                                                (s.rule->>'weekday')::int, coalesce((s.rule->>'nth')::int,1)) then
        continue;
      end if;
      ts := private.local_ts(d, s.rule->>'time');
      if ts < now() then continue; end if;
      key := d::text;
      insert into public.events(slug, title, summary, body, topic, starts_at, ends_at, venue, online_url, registration_url,
                                image, flyer, video_url, category, series_id, occurrence_key, is_flagship, faqs, resources, status)
      values (s.slug || '-' || key, coalesce(tmpl->>'title', s.title), tmpl->>'summary', tmpl->>'body', null,
              ts, ts + make_interval(mins => dur), tmpl->>'venue', coalesce(s.zoom_url, tmpl->>'online_url'),
              tmpl->>'registration_url', tmpl->>'image', tmpl->>'flyer', tmpl->>'video_url', coalesce(tmpl->>'category','Programme'),
              s.id, key, s.is_flagship, coalesce(tmpl->'faqs','[]'::jsonb), coalesce(tmpl->'resources','[]'::jsonb), 'published')
      on conflict do nothing;
      if found then created := created + 1; end if;
    end loop;
  end loop;

  -- annual series: once this year's edition exists (or has passed), draft next year's for review
  for s in select * from public.event_series where active and auto_rollover and recurrence = 'annual' loop
    select * into last_ev from public.events where series_id = s.id order by starts_at desc limit 1;
    yr := coalesce(extract(year from last_ev.starts_at)::int, extract(year from now())::int - 1) + 1;
    -- only roll forward once the latest edition is within 9 months or already past, and never more than a year ahead
    if last_ev.id is not null and last_ev.starts_at > now() + interval '9 months' then continue; end if;
    if yr > extract(year from now())::int + 1 then continue; end if;
    key := yr::text;
    if exists (select 1 from public.events where series_id = s.id and occurrence_key = key) then continue; end if;

    if s.rule ? 'day' then
      target := make_date(yr, (s.rule->>'month')::int, (s.rule->>'day')::int);
    elsif s.rule ? 'month' then
      target := private.nth_weekday(yr, (s.rule->>'month')::int, (s.rule->>'weekday')::int, coalesce((s.rule->>'nth')::int,1));
    elsif last_ev.id is not null then
      -- same weekday, same week of the year as last time
      target := ((last_ev.starts_at at time zone 'Europe/London')::date + 364);
    else
      continue;
    end if;
    dur := coalesce((s.rule->>'duration_minutes')::int, case when last_ev.id is not null then (extract(epoch from (last_ev.ends_at - last_ev.starts_at))/60)::int end, 180);
    ts := private.local_ts(target, coalesce(s.rule->>'time', to_char(last_ev.starts_at at time zone 'Europe/London','HH24:MI')));

    insert into public.events(slug, title, summary, body, starts_at, ends_at, venue, address, online_url, registration_url,
                              image, flyer, video_url, category, series_id, occurrence_key, is_flagship, speakers, faqs, resources,
                              needs_review, rolled_from, status)
    values (
      private.slugify(regexp_replace(coalesce(last_ev.title, s.title), '\s*(19|20)\d{2}\s*', ' ', 'g')) || '-' || yr,
      regexp_replace(coalesce(last_ev.title, s.title), '(19|20)\d{2}', yr::text, 'g'),
      coalesce(last_ev.summary, s.template->>'summary'),
      coalesce(last_ev.body, s.template->>'body'),
      ts, ts + make_interval(mins => dur),
      coalesce(last_ev.venue, s.template->>'venue'), coalesce(last_ev.address, s.template->>'address'),
      coalesce(last_ev.online_url, s.zoom_url),
      null,  -- last year's registration link is never carried over as current
      coalesce(last_ev.image, s.template->>'image'), null, coalesce(last_ev.video_url, s.template->>'video_url'),
      coalesce(last_ev.category, s.template->>'category', 'Major event'), s.id, key, s.is_flagship,
      '[]'::jsonb, coalesce(last_ev.faqs, s.template->'faqs', '[]'::jsonb), coalesce(last_ev.resources, s.template->'resources', '[]'::jsonb),
      array['date','venue','registration_url','flyer','speakers'], last_ev.id, 'review')
    on conflict do nothing;
    if found then rolled := rolled + 1; end if;
  end loop;

  return jsonb_build_object('created_sessions', created, 'rolled_over', rolled, 'at', now());
end $function$
;

CREATE OR REPLACE FUNCTION public.server_claim_health_hour(p_secret text, p_window integer DEFAULT 32)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare ev record; d uuid; recips jsonb;
begin
  perform private.check_secret('server', p_secret);
  select e.* into ev from public.events e
    join public.event_series s on s.id = e.series_id and s.slug = 'health-hour'
   where e.status = 'published'
     and e.starts_at > now()
     and e.starts_at <= now() + make_interval(mins => p_window)
     and not exists (select 1 from public.dispatches x where x.event_id = e.id and x.channel = 'health_hour_link')
   order by e.starts_at limit 1;
  if not found then return jsonb_build_object('event', null); end if;

  insert into public.dispatches(event_id, channel, status) values (ev.id, 'health_hour_link', 'sending')
  on conflict do nothing returning id into d;
  if d is null then return jsonb_build_object('event', null); end if;

  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'email', email, 'name', name, 'token', unsubscribe_token,
                                               'list', case when health_hour then 'health_hour' else 'newsletter' end)), '[]'::jsonb)
    into recips from public.subscribers
   where status = 'active' and zoom_reminders and (health_hour or newsletter);
  update public.dispatches set recipients = jsonb_array_length(recips) where id = d;

  return jsonb_build_object(
    'dispatch_id', d,
    'event', jsonb_build_object('id', ev.id, 'slug', ev.slug, 'title', ev.title, 'topic', ev.topic, 'summary', ev.summary,
                                'starts_at', ev.starts_at, 'ends_at', ev.ends_at, 'speakers', ev.speakers, 'flyer', coalesce(ev.flyer, ev.image),
                                'online_url', coalesce(ev.online_url, (select zoom_url from public.event_series where id = ev.series_id))),
    'recipients', recips);
end $function$
;

CREATE OR REPLACE FUNCTION public.server_finish_dispatch(p_secret text, p_dispatch uuid, p_results jsonb, p_error text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare ok int; bad int;
begin
  perform private.check_secret('server', p_secret);
  insert into public.delivery_log(dispatch_id, subscriber_id, email, status, provider_id, error)
  select p_dispatch, (r->>'id')::uuid, r->>'email', r->>'status', r->>'provider_id', r->>'error'
    from jsonb_array_elements(coalesce(p_results,'[]'::jsonb)) r;
  select count(*) filter (where status = 'sent'), count(*) filter (where status <> 'sent')
    into ok, bad from public.delivery_log where dispatch_id = p_dispatch;
  update public.dispatches set sent_count = ok, failed_count = bad, error = p_error, finished_at = now(),
    status = case when p_error is not null and ok = 0 then 'failed'
                  when bad > 0 and ok > 0 then 'partial'
                  when bad > 0 then 'failed'
                  when recipients = 0 then 'skipped'
                  else 'sent' end
  where id = p_dispatch;
  return jsonb_build_object('ok', true, 'sent', ok, 'failed', bad);
end $function$
;

CREATE OR REPLACE FUNCTION public.server_record_donation(p_secret text, p_provider text, p_ref text, p_amount_minor bigint, p_currency text, p_status text, p_name text, p_email text, p_gift_aid boolean, p_frequency text, p_mode text, p_raw jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.check_secret('server', p_secret);
  insert into public.donations(provider, provider_ref, amount_minor, currency, status, donor_name, donor_email, gift_aid, frequency, mode, raw)
  values (p_provider, p_ref, p_amount_minor, upper(p_currency), p_status, p_name, lower(p_email), coalesce(p_gift_aid,false), coalesce(p_frequency,'one-off'), p_mode, p_raw)
  on conflict (provider, provider_ref) do update set
    status = excluded.status,
    amount_minor = excluded.amount_minor,
    donor_name = coalesce(excluded.donor_name, public.donations.donor_name),
    donor_email = coalesce(excluded.donor_email, public.donations.donor_email),
    raw = excluded.raw;
  return jsonb_build_object('ok', true);
end $function$
;

CREATE OR REPLACE FUNCTION public.server_run_scheduler(p_secret text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.check_secret('server', p_secret);
  return private.run_scheduler();
end $function$
;

CREATE OR REPLACE FUNCTION private.snapshot(lbl text DEFAULT 'Automatic daily backup'::text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare t text; d jsonb := '{}'::jsonb; r jsonb; nid bigint;
begin
  foreach t in array array['pages','events','event_series','cards','nav_items','people','partners','resources','videos','gallery','faqs','jobs','settings','media_assets'] loop
    execute format('select coalesce(jsonb_agg(to_jsonb(x)), ''[]''::jsonb) from public.%I x', t) into r;
    d := d || jsonb_build_object(t, r);
  end loop;
  insert into public.backups(label, data, bytes) values (lbl, d, length(d::text)) returning id into nid;
  delete from public.backups where id not in (select id from public.backups order by created_at desc limit 30);
  delete from public.content_versions where at < now() - interval '365 days';
  return nid;
end $function$
;

CREATE OR REPLACE FUNCTION public.submit_enquiry(p_name text, p_email text, p_phone text, p_topic text, p_message text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if coalesce(trim(p_name),'') = '' or coalesce(trim(p_message),'') = '' then
    raise exception 'missing fields' using errcode = '22023';
  end if;
  if lower(trim(p_email)) !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'invalid email' using errcode = '22023';
  end if;
  insert into public.enquiries(name, email, phone, topic, message)
  values (left(trim(p_name),120), lower(trim(p_email)), left(p_phone,40), left(p_topic,60), left(p_message,5000));
  return jsonb_build_object('ok', true);
end $function$
;

CREATE OR REPLACE FUNCTION public.subscribe(p_email text, p_name text DEFAULT NULL::text, p_newsletter boolean DEFAULT true, p_health_hour boolean DEFAULT false, p_consent_text text DEFAULT NULL::text, p_source text DEFAULT 'website'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_email text := lower(trim(p_email));
begin
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' or length(v_email) > 254 then
    raise exception 'invalid email' using errcode = '22023';
  end if;
  if not coalesce(p_newsletter,false) and not coalesce(p_health_hour,false) then
    raise exception 'choose at least one list' using errcode = '22023';
  end if;
  insert into public.subscribers(email, name, newsletter, health_hour, consent_text, consent_at, source, status, zoom_reminders)
  values (v_email, nullif(left(trim(p_name),120),''), coalesce(p_newsletter,false), coalesce(p_health_hour,false),
          left(p_consent_text, 600), now(), left(p_source, 60), 'active', true)
  on conflict (email) do update set
    name = coalesce(excluded.name, public.subscribers.name),
    newsletter = public.subscribers.newsletter or excluded.newsletter,
    health_hour = public.subscribers.health_hour or excluded.health_hour,
    zoom_reminders = public.subscribers.zoom_reminders or excluded.health_hour,
    consent_text = excluded.consent_text,
    consent_at = now(),
    status = 'active';
  return jsonb_build_object('ok', true);
end $function$
;

CREATE OR REPLACE FUNCTION private.touch_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin new.updated_at = now(); return new; end $function$
;

CREATE OR REPLACE FUNCTION public.track_event(p_kind text, p_path text DEFAULT NULL::text, p_label text DEFAULT NULL::text, p_visit text DEFAULT NULL::text, p_event uuid DEFAULT NULL::uuid, p_value bigint DEFAULT NULL::bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if p_kind <> all (array['video_play','video_complete','cta_click','search',
                          'registration_start','registration_complete','download',
                          'outbound','share','newsletter_signup','social_click','social_visit']) then
    return;
  end if;
  insert into public.web_events (kind, path, label, visit_id, event_id, value_minor)
  values (p_kind, left(coalesce(p_path,''), 300), left(coalesce(p_label,''), 200),
          left(coalesce(p_visit,''), 64), p_event,
          case when p_value between 0 and 100000000 then p_value else null end);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.track_view(p_path text, p_title text DEFAULT NULL::text, p_ref text DEFAULT NULL::text, p_device text DEFAULT NULL::text, p_visit text DEFAULT NULL::text, p_visitor text DEFAULT NULL::text, p_event uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_host text; v_slug text; v_event uuid := p_event; v_path text;
begin
  if p_path is null or btrim(p_path) = '' then return; end if;
  v_path := left(btrim(p_path), 300);

  begin
    v_host := nullif(lower(regexp_replace(coalesce(p_ref,''), '^https?://([^/]+).*$', '\1')), '');
    if v_host is not null and v_host like '%cahn%' then v_host := null; end if;
  exception when others then v_host := null; end;

  if v_event is null and v_path like '/events/%' then
    v_slug := split_part(trim(leading '/' from v_path), '/', 2);
    if v_slug <> '' then
      select id into v_event from public.events where slug = v_slug limit 1;
    end if;
  end if;

  insert into public.page_views (path, title, ref_host, device, visit_id, visitor_key, event_id)
  values (v_path, left(coalesce(p_title,''), 200), coalesce(v_host,''),
          case when p_device in ('mobile','tablet','desktop') then p_device else null end,
          left(coalesce(p_visit,''), 64), left(coalesce(p_visitor,''), 64), v_event);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.unsubscribe(p_token uuid, p_scope text DEFAULT 'all'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare n int;
begin
  update public.subscribers set
    newsletter = case when p_scope in ('all','newsletter') then false else newsletter end,
    health_hour = case when p_scope in ('all','health_hour') then false else health_hour end,
    zoom_reminders = case when p_scope in ('all','health_hour') then false else zoom_reminders end
  where unsubscribe_token = p_token;
  get diagnostics n = row_count;
  update public.subscribers set status = 'unsubscribed'
  where unsubscribe_token = p_token and not newsletter and not health_hour;
  return jsonb_build_object('ok', n > 0);
end $function$
;

CREATE OR REPLACE FUNCTION private.version()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare j jsonb := to_jsonb(old);
begin
  if tg_op = 'UPDATE' and (to_jsonb(new) - 'updated_at' - 'draft' - 'draft_at') = (j - 'updated_at' - 'draft' - 'draft_at') then return new; end if;
  insert into public.content_versions(tbl, row_id, action, data, title, actor, actor_email)
  values (tg_table_name, coalesce(j->>'id', j->>'key'), lower(tg_op), j - 'draft' - 'draft_at',
          coalesce(j->>'title', j->>'label', j->>'name', j->>'question', j->>'key', j->>'caption'),
          auth.uid(), (select email from public.profiles where id = auth.uid()));
  return coalesce(new, old);
end $function$
;
