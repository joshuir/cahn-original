-- CAHN CRM · Row level security and policies
-- Exported from Supabase project bqeaazdsuykkhclpmnbm on 2026-11-28 (schema only, no data).
set check_function_bodies = off;
set search_path = public, extensions;

alter table public.activities enable row level security;
alter table public.audit_log enable row level security;
alter table public.auth_events enable row level security;
alter table public.backups enable row level security;
alter table public.campaigns enable row level security;
alter table public.cards enable row level security;
alter table public.contacts enable row level security;
alter table public.content_versions enable row level security;
alter table public.delivery_log enable row level security;
alter table public.discount_codes enable row level security;
alter table public.dispatches enable row level security;
alter table public.donations enable row level security;
alter table public.enquiries enable row level security;
alter table public.event_categories enable row level security;
alter table public.event_registrations enable row level security;
alter table public.event_series enable row level security;
alter table public.events enable row level security;
alter table public.faqs enable row level security;
alter table public.gallery enable row level security;
alter table public.hh_questions enable row level security;
alter table public.import_tokens enable row level security;
alter table public.jobs enable row level security;
alter table public.leads enable row level security;
alter table public.media_assets enable row level security;
alter table public.nav_items enable row level security;
alter table public.page_body_archive enable row level security;
alter table public.page_drafts enable row level security;
alter table public.page_views enable row level security;
alter table public.pages enable row level security;
alter table public.pages_backup_2026_11_09 enable row level security;
alter table public.partners enable row level security;
alter table public.people enable row level security;
alter table public.pipeline_stages enable row level security;
alter table public.pipelines enable row level security;
alter table public.profiles enable row level security;
alter table public.resources enable row level security;
alter table public.segment_members enable row level security;
alter table public.segments enable row level security;
alter table public.settings enable row level security;
alter table public.subscribers enable row level security;
alter table public.tasks enable row level security;
alter table public.ticket_types enable row level security;
alter table public.translations enable row level security;
alter table public.videos enable row level security;
alter table public.web_events enable row level security;

create policy "crm delete activities" on public.activities as PERMISSIVE for DELETE to authenticated
  using (crm_can('activities'::text, 'delete'::text));
create policy "crm read activities" on public.activities as PERMISSIVE for SELECT to authenticated
  using (crm_can('activities'::text, 'read'::text));
create policy "crm write activities" on public.activities as PERMISSIVE for ALL to authenticated
  using (crm_can('activities'::text, 'write'::text))
  with check (crm_can('activities'::text, 'write'::text));
create policy "editors read" on public.audit_log as PERMISSIVE for SELECT to authenticated
  using (is_editor());
create policy "admins read auth events" on public.auth_events as PERMISSIVE for SELECT to authenticated
  using (is_admin());
create policy "insert own auth events" on public.auth_events as PERMISSIVE for INSERT to authenticated
  with check ((user_id = auth.uid()));
create policy "admins read" on public.backups as PERMISSIVE for SELECT to public
  using (is_admin());
create policy "crm delete campaigns" on public.campaigns as PERMISSIVE for DELETE to authenticated
  using (crm_can('campaigns'::text, 'delete'::text));
create policy "crm read campaigns" on public.campaigns as PERMISSIVE for SELECT to authenticated
  using (crm_can('campaigns'::text, 'read'::text));
create policy "crm write campaigns" on public.campaigns as PERMISSIVE for ALL to authenticated
  using (crm_can('campaigns'::text, 'write'::text))
  with check (crm_can('campaigns'::text, 'write'::text));
create policy "editors write" on public.cards as PERMISSIVE for ALL to public
  using (can_edit('cards'::text))
  with check (can_edit('cards'::text));
create policy "read published" on public.cards as PERMISSIVE for SELECT to public
  using (((status = 'published'::text) OR is_editor()));
create policy "crm delete contacts" on public.contacts as PERMISSIVE for DELETE to authenticated
  using (crm_can('contacts'::text, 'delete'::text));
create policy "crm read contacts" on public.contacts as PERMISSIVE for SELECT to authenticated
  using (crm_can('contacts'::text, 'read'::text));
create policy "crm write contacts" on public.contacts as PERMISSIVE for ALL to authenticated
  using (crm_can('contacts'::text, 'write'::text))
  with check (crm_can('contacts'::text, 'write'::text));
create policy "editors read" on public.content_versions as PERMISSIVE for SELECT to public
  using (is_editor());
create policy "editors read" on public.delivery_log as PERMISSIVE for SELECT to authenticated
  using (is_editor());
create policy "editors manage discounts" on public.discount_codes as PERMISSIVE for ALL to authenticated
  using (is_editor())
  with check (is_editor());
create policy "editors read" on public.dispatches as PERMISSIVE for SELECT to authenticated
  using (is_editor());
create policy "editors read" on public.donations as PERMISSIVE for SELECT to authenticated
  using (is_editor());
create policy "admins delete" on public.enquiries as PERMISSIVE for DELETE to authenticated
  using (is_admin());
create policy "editors manage" on public.enquiries as PERMISSIVE for UPDATE to authenticated
  using (is_editor())
  with check (is_editor());
create policy "editors read" on public.enquiries as PERMISSIVE for SELECT to authenticated
  using (is_editor());
create policy "editors manage categories" on public.event_categories as PERMISSIVE for ALL to authenticated
  using (is_editor())
  with check (is_editor());
create policy "public read categories" on public.event_categories as PERMISSIVE for SELECT to anon, authenticated
  using (active);
create policy "crm delete event_registrations" on public.event_registrations as PERMISSIVE for DELETE to authenticated
  using (crm_can('registrations'::text, 'delete'::text));
create policy "crm read event_registrations" on public.event_registrations as PERMISSIVE for SELECT to authenticated
  using (crm_can('registrations'::text, 'read'::text));
create policy "crm write event_registrations" on public.event_registrations as PERMISSIVE for ALL to authenticated
  using (crm_can('registrations'::text, 'write'::text))
  with check (crm_can('registrations'::text, 'write'::text));
create policy "editors write" on public.event_series as PERMISSIVE for ALL to public
  using (can_edit('event_series'::text))
  with check (can_edit('event_series'::text));
create policy "read all" on public.event_series as PERMISSIVE for SELECT to public
  using (true);
create policy "editors write" on public.events as PERMISSIVE for ALL to public
  using (can_edit('events'::text))
  with check (can_edit('events'::text));
create policy "read published" on public.events as PERMISSIVE for SELECT to public
  using (((status = 'published'::text) OR is_editor()));
create policy "editors write" on public.faqs as PERMISSIVE for ALL to public
  using (can_edit('faqs'::text))
  with check (can_edit('faqs'::text));
create policy "read published" on public.faqs as PERMISSIVE for SELECT to public
  using (((status = 'published'::text) OR is_editor()));
create policy "editors write" on public.gallery as PERMISSIVE for ALL to public
  using (can_edit('gallery'::text))
  with check (can_edit('gallery'::text));
create policy "read published" on public.gallery as PERMISSIVE for SELECT to public
  using (((status = 'published'::text) OR is_editor()));
create policy hh_questions_anon_insert on public.hh_questions as PERMISSIVE for INSERT to anon, authenticated
  with check (true);
create policy hh_questions_auth_read on public.hh_questions as PERMISSIVE for SELECT to authenticated
  using (true);
create policy "editors write" on public.jobs as PERMISSIVE for ALL to public
  using (can_edit('jobs'::text))
  with check (can_edit('jobs'::text));
create policy "read published" on public.jobs as PERMISSIVE for SELECT to public
  using (((status = 'published'::text) OR is_editor()));
create policy "crm delete leads" on public.leads as PERMISSIVE for DELETE to authenticated
  using (crm_can('leads'::text, 'delete'::text));
create policy "crm read leads" on public.leads as PERMISSIVE for SELECT to authenticated
  using (crm_can('leads'::text, 'read'::text));
create policy "crm write leads" on public.leads as PERMISSIVE for ALL to authenticated
  using (crm_can('leads'::text, 'write'::text))
  with check (crm_can('leads'::text, 'write'::text));
create policy "editors write" on public.media_assets as PERMISSIVE for ALL to public
  using (can_edit('media_assets'::text))
  with check (can_edit('media_assets'::text));
create policy "read all" on public.media_assets as PERMISSIVE for SELECT to public
  using (true);
create policy "editors write" on public.nav_items as PERMISSIVE for ALL to public
  using (can_edit('nav_items'::text))
  with check (can_edit('nav_items'::text));
create policy "read all" on public.nav_items as PERMISSIVE for SELECT to public
  using (true);
create policy "editors read" on public.page_drafts as PERMISSIVE for SELECT to public
  using (is_editor());
create policy "editors write" on public.page_drafts as PERMISSIVE for ALL to public
  using (can_edit('pages'::text))
  with check (can_edit('pages'::text));
create policy "crm read page_views" on public.page_views as PERMISSIVE for SELECT to authenticated
  using (crm_can('reports'::text, 'read'::text));
create policy "editors write" on public.pages as PERMISSIVE for ALL to public
  using (can_edit('pages'::text))
  with check (can_edit('pages'::text));
create policy "read published" on public.pages as PERMISSIVE for SELECT to public
  using (((status = 'published'::text) OR is_editor()));
create policy "editors write" on public.partners as PERMISSIVE for ALL to public
  using (can_edit('partners'::text))
  with check (can_edit('partners'::text));
create policy "read published" on public.partners as PERMISSIVE for SELECT to public
  using (((status = 'published'::text) OR is_editor()));
create policy "editors write" on public.people as PERMISSIVE for ALL to public
  using (can_edit('people'::text))
  with check (can_edit('people'::text));
create policy "read published" on public.people as PERMISSIVE for SELECT to public
  using (((status = 'published'::text) OR is_editor()));
create policy "crm delete pipeline_stages" on public.pipeline_stages as PERMISSIVE for DELETE to authenticated
  using (crm_can('leads'::text, 'delete'::text));
create policy "crm read pipeline_stages" on public.pipeline_stages as PERMISSIVE for SELECT to authenticated
  using (crm_can('leads'::text, 'read'::text));
create policy "crm write pipeline_stages" on public.pipeline_stages as PERMISSIVE for ALL to authenticated
  using (crm_can('leads'::text, 'write'::text))
  with check (crm_can('leads'::text, 'write'::text));
create policy "crm delete pipelines" on public.pipelines as PERMISSIVE for DELETE to authenticated
  using (crm_can('leads'::text, 'delete'::text));
create policy "crm read pipelines" on public.pipelines as PERMISSIVE for SELECT to authenticated
  using (crm_can('leads'::text, 'read'::text));
create policy "crm write pipelines" on public.pipelines as PERMISSIVE for ALL to authenticated
  using (crm_can('leads'::text, 'write'::text))
  with check (crm_can('leads'::text, 'write'::text));
create policy "admin manage" on public.profiles as PERMISSIVE for ALL to authenticated
  using (is_admin())
  with check (is_admin());
create policy "read own or admin" on public.profiles as PERMISSIVE for SELECT to authenticated
  using (((id = auth.uid()) OR is_admin()));
create policy "editors write" on public.resources as PERMISSIVE for ALL to public
  using (can_edit('resources'::text))
  with check (can_edit('resources'::text));
create policy "read published" on public.resources as PERMISSIVE for SELECT to public
  using (((status = 'published'::text) OR is_editor()));
create policy "crm delete segment_members" on public.segment_members as PERMISSIVE for DELETE to authenticated
  using (crm_can('segments'::text, 'delete'::text));
create policy "crm read segment_members" on public.segment_members as PERMISSIVE for SELECT to authenticated
  using (crm_can('segments'::text, 'read'::text));
create policy "crm write segment_members" on public.segment_members as PERMISSIVE for ALL to authenticated
  using (crm_can('segments'::text, 'write'::text))
  with check (crm_can('segments'::text, 'write'::text));
create policy "crm delete segments" on public.segments as PERMISSIVE for DELETE to authenticated
  using (crm_can('segments'::text, 'delete'::text));
create policy "crm read segments" on public.segments as PERMISSIVE for SELECT to authenticated
  using (crm_can('segments'::text, 'read'::text));
create policy "crm write segments" on public.segments as PERMISSIVE for ALL to authenticated
  using (crm_can('segments'::text, 'write'::text))
  with check (crm_can('segments'::text, 'write'::text));
create policy "editors write" on public.settings as PERMISSIVE for ALL to public
  using (can_edit('settings'::text))
  with check (can_edit('settings'::text));
create policy "read all" on public.settings as PERMISSIVE for SELECT to public
  using (true);
create policy "admins delete" on public.subscribers as PERMISSIVE for DELETE to authenticated
  using (is_admin());
create policy "editors manage" on public.subscribers as PERMISSIVE for UPDATE to authenticated
  using (is_editor())
  with check (is_editor());
create policy "editors read" on public.subscribers as PERMISSIVE for SELECT to authenticated
  using (is_editor());
create policy "crm delete tasks" on public.tasks as PERMISSIVE for DELETE to authenticated
  using (crm_can('tasks'::text, 'delete'::text));
create policy "crm read tasks" on public.tasks as PERMISSIVE for SELECT to authenticated
  using (crm_can('tasks'::text, 'read'::text));
create policy "crm write tasks" on public.tasks as PERMISSIVE for ALL to authenticated
  using (crm_can('tasks'::text, 'write'::text))
  with check (crm_can('tasks'::text, 'write'::text));
create policy "editors manage tickets" on public.ticket_types as PERMISSIVE for ALL to authenticated
  using (is_editor())
  with check (is_editor());
create policy "public read tickets" on public.ticket_types as PERMISSIVE for SELECT to anon, authenticated
  using (active);
create policy "editors read all translations" on public.translations as PERMISSIVE for SELECT to authenticated
  using (can_edit('settings'::text));
create policy "editors write translations" on public.translations as PERMISSIVE for ALL to authenticated
  using (can_edit('settings'::text))
  with check (can_edit('settings'::text));
create policy "public reads translations" on public.translations as PERMISSIVE for SELECT to anon, authenticated
  using ((target <> ''::text));
create policy "editors write" on public.videos as PERMISSIVE for ALL to public
  using (can_edit('videos'::text))
  with check (can_edit('videos'::text));
create policy "read published" on public.videos as PERMISSIVE for SELECT to public
  using (((status = 'published'::text) OR is_editor()));
create policy "crm read web_events" on public.web_events as PERMISSIVE for SELECT to authenticated
  using (crm_can('reports'::text, 'read'::text));
create policy "media editors delete" on storage.objects as PERMISSIVE for DELETE to authenticated
  using (((bucket_id = 'media'::text) AND is_editor()));
create policy "media editors insert" on storage.objects as PERMISSIVE for INSERT to authenticated
  with check (((bucket_id = 'media'::text) AND is_editor()));
create policy "media editors update" on storage.objects as PERMISSIVE for UPDATE to authenticated
  using (((bucket_id = 'media'::text) AND is_editor()));
create policy "media public read" on storage.objects as PERMISSIVE for SELECT to public
  using ((bucket_id = 'media'::text));
create policy "tmp instagram import" on storage.objects as PERMISSIVE for INSERT to authenticated
  with check (false);
