-- CAHN CRM · Views and SQL functions
-- Exported from Supabase project bqeaazdsuykkhclpmnbm on 2026-11-28 (schema only, no data).
set check_function_bodies = off;
set search_path = public, extensions;

create or replace view public.crm_funnel with (security_invoker=true) as
 WITH ranked AS (
         SELECT p.id AS pipeline_id,
            p.kind,
            p.name AS pipeline,
            s.id AS stage_id,
            s.name AS stage,
            s.sort,
            s.is_won,
            s.is_lost,
            s.sla_days
           FROM pipelines p
             JOIN pipeline_stages s ON s.pipeline_id = p.id
        ), reached AS (
         SELECT r.pipeline_id,
            r.kind,
            r.pipeline,
            r.stage_id,
            r.stage,
            r.sort,
            r.is_won,
            r.is_lost,
            r.sla_days,
            ( SELECT count(*) AS count
                   FROM leads l
                     JOIN pipeline_stages ls ON ls.id = l.stage_id
                  WHERE l.pipeline_id = r.pipeline_id AND ls.sort >= r.sort) AS reached,
            ( SELECT count(*) AS count
                   FROM leads l
                  WHERE l.pipeline_id = r.pipeline_id AND l.stage_id = r.stage_id AND l.status = 'open'::text) AS here,
            ( SELECT count(*) AS count
                   FROM leads l
                  WHERE l.pipeline_id = r.pipeline_id AND l.stage_id = r.stage_id AND l.status = 'open'::text AND r.sla_days IS NOT NULL AND l.stage_entered_at < (now() - ((r.sla_days || ' days'::text)::interval))) AS overdue
           FROM ranked r
        )
 SELECT kind,
    pipeline,
    pipeline_id,
    stage_id,
    stage,
    sort,
    is_won,
    is_lost,
    here,
    reached,
    overdue,
    lead(reached) OVER (PARTITION BY pipeline_id ORDER BY sort) AS reached_next,
        CASE
            WHEN reached > 0 THEN round(100.0 * COALESCE(lead(reached) OVER (PARTITION BY pipeline_id ORDER BY sort), 0::bigint)::numeric / reached::numeric, 1)
            ELSE NULL::numeric
        END AS to_next_pct
   FROM reached
  ORDER BY pipeline, sort;

create or replace view public.crm_lead_sources with (security_invoker=true) as
 SELECT COALESCE(NULLIF(source, ''::text), 'unknown'::text) AS source,
    count(*) AS leads,
    count(*) FILTER (WHERE status = 'won'::text) AS won,
    count(*) FILTER (WHERE status = 'lost'::text) AS lost,
    count(*) FILTER (WHERE status = 'open'::text) AS open,
    round(100.0 * count(*) FILTER (WHERE status = 'won'::text)::numeric / NULLIF(count(*) FILTER (WHERE status = ANY (ARRAY['won'::text, 'lost'::text])), 0)::numeric, 1) AS win_pct,
    max(opened_at) AS latest
   FROM leads l
  GROUP BY (COALESCE(NULLIF(source, ''::text), 'unknown'::text))
  ORDER BY (count(*)) DESC;

create or replace view public.crm_overview with (security_invoker=true) as
 SELECT ( SELECT count(*) AS count
           FROM contacts
          WHERE contacts.status = 'active'::text) AS contacts,
    ( SELECT count(*) AS count
           FROM contacts
          WHERE contacts.status = 'active'::text AND contacts.marketing_ok) AS subscribed,
    ( SELECT count(*) AS count
           FROM contacts
          WHERE contacts.first_seen_at > (now() - '30 days'::interval)) AS new_30d,
    ( SELECT count(*) AS count
           FROM leads
          WHERE leads.status = 'open'::text) AS leads_open,
    ( SELECT count(*) AS count
           FROM leads
          WHERE leads.status = 'won'::text AND leads.closed_at > (now() - '90 days'::interval)) AS won_90d,
    ( SELECT count(*) AS count
           FROM leads l
             JOIN pipeline_stages s ON s.id = l.stage_id
          WHERE l.status = 'open'::text AND s.sla_days IS NOT NULL AND l.stage_entered_at < (now() - ((s.sla_days || ' days'::text)::interval))) AS leads_overdue,
    ( SELECT count(*) AS count
           FROM tasks
          WHERE tasks.done_at IS NULL AND tasks.due_at < now()) AS tasks_overdue,
    ( SELECT count(*) AS count
           FROM tasks
          WHERE tasks.done_at IS NULL) AS tasks_open,
    ( SELECT count(*) AS count
           FROM activities
          WHERE activities.occurred_at > (now() - '7 days'::interval)) AS activity_7d,
    ( SELECT count(*) AS count
           FROM event_registrations
          WHERE event_registrations.status = 'registered'::text) AS registered,
    ( SELECT count(*) AS count
           FROM event_registrations
          WHERE event_registrations.status = 'attended'::text) AS attended;

create or replace view public.crm_staff_activity with (security_invoker=true) as
 SELECT id,
    full_name,
    email,
    role,
    status,
    ( SELECT count(*) AS count
           FROM leads l
          WHERE l.owner = pr.id AND l.status = 'open'::text) AS leads_open,
    ( SELECT count(*) AS count
           FROM tasks t
          WHERE t.assignee = pr.id AND t.done_at IS NULL) AS tasks_open,
    ( SELECT count(*) AS count
           FROM tasks t
          WHERE t.assignee = pr.id AND t.done_at IS NULL AND t.due_at < now()) AS tasks_overdue,
    ( SELECT count(*) AS count
           FROM tasks t
          WHERE t.done_by = pr.id AND t.done_at > (now() - '30 days'::interval)) AS done_30d,
    ( SELECT count(*) AS count
           FROM activities a
          WHERE a.actor = pr.id AND a.occurred_at > (now() - '30 days'::interval)) AS logged_30d,
    ( SELECT max(a.occurred_at) AS max
           FROM activities a
          WHERE a.actor = pr.id) AS last_logged
   FROM profiles pr
  ORDER BY full_name;

create or replace view public.crm_contact_summary with (security_invoker=true) as
 SELECT id,
    name,
    email,
    email_key,
    phone,
    postcode,
    tags,
    marketing_ok,
    status,
    first_source,
    first_seen_at,
    last_seen_at,
    ( SELECT count(*) AS count
           FROM activities a
          WHERE a.contact_id = c.id) AS activities,
    ( SELECT count(*) AS count
           FROM leads l
          WHERE l.contact_id = c.id AND l.status = 'open'::text) AS leads_open,
    ( SELECT count(*) AS count
           FROM event_registrations r
          WHERE r.contact_id = c.id AND r.status = 'attended'::text) AS attended,
    ( SELECT COALESCE(sum(d.amount_minor), 0::numeric) AS "coalesce"
           FROM donations d
          WHERE d.contact_id = c.id AND d.status = 'succeeded'::text) AS given_minor,
    ( SELECT count(*) AS count
           FROM donations d
          WHERE d.contact_id = c.id AND d.status = 'succeeded'::text) AS gifts
   FROM contacts c;

create or replace view public.analytics_daily with (security_invoker=true) as
 SELECT date_trunc('day'::text, at)::date AS day,
    count(*) AS views,
    count(DISTINCT visit_id) FILTER (WHERE visit_id <> ''::text) AS visits,
    count(DISTINCT visitor_key) FILTER (WHERE visitor_key <> ''::text) AS known_visitors
   FROM page_views
  GROUP BY (date_trunc('day'::text, at)::date)
  ORDER BY (date_trunc('day'::text, at)::date);

create or replace view public.analytics_top_pages with (security_invoker=true) as
 SELECT path,
    max(title) AS title,
    count(*) AS views,
    count(DISTINCT visit_id) FILTER (WHERE visit_id <> ''::text) AS visits,
    max(at) AS last_seen
   FROM page_views
  GROUP BY path
  ORDER BY (count(*)) DESC;

create or replace view public.analytics_sources with (security_invoker=true) as
 SELECT COALESCE(NULLIF(ref_host, ''::text), 'direct'::text) AS source,
    count(*) AS views,
    count(DISTINCT visit_id) FILTER (WHERE visit_id <> ''::text) AS visits
   FROM page_views
  GROUP BY (COALESCE(NULLIF(ref_host, ''::text), 'direct'::text))
  ORDER BY (count(*)) DESC;

create or replace view public.analytics_devices with (security_invoker=true) as
 SELECT COALESCE(device, 'unknown'::text) AS device,
    count(*) AS views,
    round(100.0 * count(*)::numeric / NULLIF(sum(count(*)) OVER (), 0::numeric), 1) AS pct
   FROM page_views
  GROUP BY (COALESCE(device, 'unknown'::text))
  ORDER BY (count(*)) DESC;

create or replace view public.analytics_returning with (security_invoker=true) as
 WITH seen AS (
         SELECT page_views.visitor_key,
            count(DISTINCT date_trunc('day'::text, page_views.at)) AS days
           FROM page_views
          WHERE COALESCE(page_views.visitor_key, ''::text) <> ''::text
          GROUP BY page_views.visitor_key
        )
 SELECT count(*) FILTER (WHERE days > 1) AS "returning",
    count(*) AS known,
    round(100.0 * count(*) FILTER (WHERE days > 1)::numeric / NULLIF(count(*), 0)::numeric, 1) AS returning_pct
   FROM seen;

create or replace view public.event_performance with (security_invoker=true) as
 SELECT e.id,
    e.title,
    e.slug,
    e.starts_at,
    e.is_flagship,
    e.status,
    ec.name AS category,
    COALESCE(pv.views, 0::bigint) AS page_views,
    COALESCE(pv.visits, 0::bigint) AS visits,
    COALESCE(r.registrations, 0::bigint) AS registrations,
    COALESCE(r.tickets, 0::bigint) AS tickets,
    COALESCE(r.attended, 0::bigint) AS attended,
    COALESCE(r.waitlist, 0::bigint) AS waitlist,
    COALESCE(r.revenue_minor, 0::numeric) AS revenue_minor,
    COALESCE(r.discount_minor, 0::numeric) AS discount_minor,
    round(100.0 * COALESCE(r.registrations, 0::bigint)::numeric / NULLIF(pv.visits, 0)::numeric, 1) AS conversion_pct,
    round(100.0 * COALESCE(r.attended, 0::bigint)::numeric / NULLIF(r.registrations, 0)::numeric, 1) AS turnout_pct
   FROM events e
     LEFT JOIN event_categories ec ON ec.id = e.category_id
     LEFT JOIN ( SELECT page_views.event_id,
            count(*) AS views,
            count(DISTINCT page_views.visit_id) AS visits
           FROM page_views
          WHERE page_views.event_id IS NOT NULL
          GROUP BY page_views.event_id) pv ON pv.event_id = e.id
     LEFT JOIN ( SELECT event_registrations.event_id,
            count(*) FILTER (WHERE event_registrations.status <> 'cancelled'::text) AS registrations,
            COALESCE(sum(event_registrations.quantity) FILTER (WHERE event_registrations.status = ANY (ARRAY['registered'::text, 'attended'::text])), 0::bigint) AS tickets,
            count(*) FILTER (WHERE event_registrations.status = 'attended'::text) AS attended,
            count(*) FILTER (WHERE event_registrations.status = 'waitlist'::text) AS waitlist,
            COALESCE(sum(event_registrations.amount_minor) FILTER (WHERE event_registrations.payment_status = 'paid'::text), 0::numeric) AS revenue_minor,
            COALESCE(sum(event_registrations.discount_minor), 0::numeric) AS discount_minor
           FROM event_registrations
          GROUP BY event_registrations.event_id) r ON r.event_id = e.id;

create or replace view public.analytics_overview with (security_invoker=true) as
 SELECT ( SELECT count(*) AS count
           FROM page_views
          WHERE page_views.at > (now() - '30 days'::interval)) AS views_30d,
    ( SELECT count(DISTINCT page_views.visit_id) AS count
           FROM page_views
          WHERE page_views.at > (now() - '30 days'::interval) AND COALESCE(page_views.visit_id, ''::text) <> ''::text) AS visits_30d,
    ( SELECT count(*) AS count
           FROM page_views
          WHERE page_views.at > (now() - '7 days'::interval)) AS views_7d,
    ( SELECT count(*) AS count
           FROM subscribers
          WHERE subscribers.status = 'active'::text AND (subscribers.newsletter OR subscribers.health_hour)) AS subscribers,
    ( SELECT count(*) AS count
           FROM subscribers
          WHERE subscribers.status = 'active'::text AND subscribers.health_hour) AS hh_subscribers,
    ( SELECT count(*) AS count
           FROM event_registrations
          WHERE event_registrations.status <> 'cancelled'::text) AS registrations,
    ( SELECT count(*) AS count
           FROM event_registrations
          WHERE event_registrations.status = 'registered'::text) AS confirmed,
    ( SELECT count(*) AS count
           FROM event_registrations
          WHERE event_registrations.status = 'attended'::text) AS attended,
    ( SELECT count(*) AS count
           FROM event_registrations
          WHERE event_registrations.status = 'waitlist'::text) AS waitlisted,
    ( SELECT COALESCE(sum(event_registrations.amount_minor), 0::numeric) AS "coalesce"
           FROM event_registrations
          WHERE event_registrations.payment_status = 'paid'::text) AS revenue_minor,
    ( SELECT COALESCE(sum(event_registrations.discount_minor), 0::numeric) AS "coalesce"
           FROM event_registrations) AS discount_minor,
    ( SELECT count(*) AS count
           FROM web_events
          WHERE web_events.kind = 'video_play'::text) AS video_plays,
    ( SELECT count(*) AS count
           FROM events
          WHERE events.starts_at > now() AND events.status = 'published'::text) AS upcoming,
    ( SELECT count(*) AS count
           FROM events
          WHERE events.is_flagship) AS flagship;

CREATE OR REPLACE FUNCTION public.cahn_slugify(t text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select trim(both '-' from regexp_replace(lower(coalesce(t,'')), '[^a-z0-9]+', '-', 'g'))
$function$
;

CREATE OR REPLACE FUNCTION private.cahn_urls()
 RETURNS SETOF text
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select distinct m[1] from (
    select regexp_matches(t, '(https://www\.cahn\.org\.uk/wp-content/uploads/[^"\s'')]+\.(?:pdf|png|jpe?g|webp))', 'gi') m from (
      select coalesce(hero::text,'')||' '||coalesce(image,'')||' '||coalesce(details::text,'')||' '||coalesce(blocks::text,'')||' '||coalesce(body,'') t from public.pages
      union all select coalesce(image,'')||' '||coalesce(flyer,'') from public.events
      union all select coalesce(image,'') from public.gallery
      union all select coalesce(image,'') from public.cards
      union all select coalesce(url,'')||' '||coalesce(cover,'') from public.resources
      union all select coalesce(photo,'') from public.people
      union all select coalesce(logo,'') from public.partners
    ) s) q;
$function$
;

CREATE OR REPLACE FUNCTION public.can_edit(sec text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.mfa_ok() and exists (select 1 from public.profiles p where p.id = auth.uid()
    and (p.role = 'admin' or (p.role = 'editor' and (p.permissions is null or p.permissions ? sec))));
$function$
;

CREATE OR REPLACE FUNCTION public.crm_can(p_module text, p_action text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.mfa_ok() and exists (
    select 1 from public.profiles pr
    where pr.id = auth.uid()
      and pr.status = 'active'
      and case
            when coalesce(pr.permissions, '{}'::jsonb) -> p_module ? p_action
              then (pr.permissions -> p_module ->> p_action)::boolean
            else public.crm_role_grants(pr.role, p_module, p_action)
          end
  );
$function$
;

CREATE OR REPLACE FUNCTION public.crm_my_permissions()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(jsonb_object_agg(m.module, jsonb_build_object(
           'read',   public.crm_can(m.module,'read'),
           'write',  public.crm_can(m.module,'write'),
           'delete', public.crm_can(m.module,'delete'),
           'export', public.crm_can(m.module,'export'))), '{}'::jsonb)
  from unnest(array['contacts','leads','activities','tasks','segments',
                    'campaigns','registrations','reports','staff']) as m(module);
$function$
;

CREATE OR REPLACE FUNCTION public.crm_role_grants(p_role text, p_module text, p_action text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select case
    when p_role = 'admin' then true
    when p_role = 'crm' then
      p_module = any (array['contacts','leads','activities','tasks','segments',
                            'campaigns','registrations','reports'])
      and p_action = any (array['read','write','export'])
    when p_role = 'crm_viewer' then
      p_module = any (array['contacts','leads','activities','tasks','segments',
                            'campaigns','registrations','reports'])
      and p_action = 'read'
    when p_role = 'editor' then
      p_module = any (array['registrations','reports']) and p_action = 'read'
    else false
  end;
$function$
;

CREATE OR REPLACE FUNCTION public.current_role_name()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce((select role from public.profiles where id = auth.uid()), 'anon');
$function$
;

CREATE OR REPLACE FUNCTION public.is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.mfa_ok() and exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$function$
;

CREATE OR REPLACE FUNCTION public.is_editor()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.mfa_ok() and exists (select 1 from public.profiles where id = auth.uid() and role in ('admin','editor'));
$function$
;

CREATE OR REPLACE FUNCTION private.local_ts(p_date date, p_time text)
 RETURNS timestamp with time zone
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select ((p_date::text || ' ' || coalesce(p_time,'10:00'))::timestamp at time zone 'Europe/London');
$function$
;

CREATE OR REPLACE FUNCTION private.mfa_ok()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(auth.jwt()->>'aal','aal1') = 'aal2'
    or (not exists (select 1 from auth.mfa_factors f where f.user_id = auth.uid() and f.status = 'verified')
        and coalesce((select (s.value->>'require_mfa')::boolean from public.settings s where s.key = 'security'), false) = false);
$function$
;

CREATE OR REPLACE FUNCTION private.slugify(p text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select trim(both '-' from regexp_replace(lower(coalesce(p,'')), '[^a-z0-9]+', '-', 'g'));
$function$
;

CREATE OR REPLACE FUNCTION public.ticket_taken(p_ticket uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(sum(r.quantity), 0)::int
  from public.event_registrations r
  where r.ticket_type_id = p_ticket
    and r.status = any (array['registered','attended']);
$function$
;
