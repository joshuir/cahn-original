-- CAHN CRM · Tables, foreign keys, indexes
-- Exported from Supabase project bqeaazdsuykkhclpmnbm on 2026-11-28 (schema only, no data).
set check_function_bodies = off;
set search_path = public, extensions;

create table if not exists public.activities (
  id bigint default nextval('activities_id_seq'::regclass) not null,
  contact_id uuid,
  lead_id uuid,
  actor uuid,
  kind text not null,
  subject text,
  body text,
  occurred_at timestamp with time zone default now() not null,
  meta jsonb default '{}'::jsonb not null,
  constraint activities_pkey PRIMARY KEY (id)
);

create table if not exists public.audit_log (
  id bigint generated always as identity not null,
  actor uuid,
  actor_email text,
  action text not null,
  entity text not null,
  entity_id text,
  detail jsonb,
  at timestamp with time zone default now() not null,
  constraint audit_log_pkey PRIMARY KEY (id)
);

create table if not exists public.auth_events (
  id bigint generated always as identity not null,
  at timestamp with time zone default now() not null,
  user_id uuid default auth.uid(),
  email text,
  event text not null,
  user_agent text,
  constraint auth_events_event_check CHECK ((event = ANY (ARRAY['sign_in'::text, 'sign_out'::text, 'mfa_enrolled'::text, 'mfa_verified'::text, 'mfa_removed'::text, 'idle_sign_out'::text, 'sign_in_failed'::text]))),
  constraint auth_events_pkey PRIMARY KEY (id),
  constraint auth_events_user_agent_check CHECK ((length(user_agent) < 400))
);

create table if not exists public.backups (
  id bigint default nextval('backups_id_seq'::regclass) not null,
  created_at timestamp with time zone default now() not null,
  label text,
  data jsonb not null,
  bytes integer,
  constraint backups_pkey PRIMARY KEY (id)
);

create table if not exists public.campaigns (
  id uuid default gen_random_uuid() not null,
  name text not null,
  channel text default 'email'::text not null,
  segment_id uuid,
  subject text,
  body text,
  template text,
  status text default 'draft'::text not null,
  scheduled_for timestamp with time zone,
  sent_at timestamp with time zone,
  dispatch_id uuid,
  created_by uuid,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint campaigns_pkey PRIMARY KEY (id),
  constraint campaigns_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'scheduled'::text, 'sending'::text, 'sent'::text, 'cancelled'::text])))
);

create table if not exists public.cards (
  id uuid default gen_random_uuid() not null,
  placement text default 'home'::text not null,
  title text not null,
  subtitle text,
  href text,
  image text,
  video text,
  icon text,
  accent text default 'green'::text,
  sort integer default 0 not null,
  status text default 'published'::text not null,
  updated_at timestamp with time zone default now() not null,
  starts_at timestamp with time zone,
  ends_at timestamp with time zone,
  image_mobile text,
  image_tablet text,
  focal text,
  fit text,
  mobile_caption boolean default false not null,
  cta_label text,
  constraint cards_fit_chk CHECK (((fit IS NULL) OR (fit = ANY (ARRAY['auto'::text, 'contain'::text, 'cover'::text])))),
  constraint cards_focal_chk CHECK (((focal IS NULL) OR (focal ~ '^\d{1,3}% \d{1,3}%$'::text))),
  constraint cards_pkey PRIMARY KEY (id),
  constraint cards_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'published'::text])))
);

create table if not exists private.config (
  key text not null,
  value text not null,
  constraint config_pkey PRIMARY KEY (key)
);

create table if not exists public.contacts (
  id uuid default gen_random_uuid() not null,
  email_key text generated always as (lower(btrim(email))) stored,
  email text not null,
  name text,
  phone text,
  postcode text,
  first_source text,
  first_seen_at timestamp with time zone default now() not null,
  last_seen_at timestamp with time zone default now() not null,
  tags text[] default '{}'::text[] not null,
  marketing_ok boolean default false not null,
  notes text,
  status text default 'active'::text not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint contacts_pkey PRIMARY KEY (id),
  constraint contacts_status_check CHECK ((status = ANY (ARRAY['active'::text, 'archived'::text, 'suppressed'::text])))
);

create table if not exists public.content_versions (
  id bigint default nextval('content_versions_id_seq'::regclass) not null,
  tbl text not null,
  row_id text not null,
  action text not null,
  data jsonb not null,
  title text,
  actor uuid,
  actor_email text,
  at timestamp with time zone default now() not null,
  constraint content_versions_pkey PRIMARY KEY (id)
);

create table if not exists public.delivery_log (
  id bigint generated always as identity not null,
  dispatch_id uuid,
  subscriber_id uuid,
  email text,
  status text not null,
  provider_id text,
  error text,
  created_at timestamp with time zone default now() not null,
  constraint delivery_log_pkey PRIMARY KEY (id)
);

create table if not exists public.discount_codes (
  id uuid default gen_random_uuid() not null,
  code text not null,
  code_key text generated always as (upper(btrim(code))) stored,
  kind text not null,
  value numeric not null,
  event_id uuid,
  starts_at timestamp with time zone,
  ends_at timestamp with time zone,
  max_uses integer,
  used_count integer default 0 not null,
  min_tickets integer default 1 not null,
  active boolean default true not null,
  created_by uuid,
  created_at timestamp with time zone default now() not null,
  constraint discount_codes_kind_check CHECK ((kind = ANY (ARRAY['percent'::text, 'fixed'::text, 'early_bird'::text]))),
  constraint discount_codes_pkey PRIMARY KEY (id),
  constraint discount_value_sane CHECK ((((kind = 'percent'::text) AND (value > (0)::numeric) AND (value <= (100)::numeric)) OR ((kind = ANY (ARRAY['fixed'::text, 'early_bird'::text])) AND (value > (0)::numeric))))
);

create table if not exists public.dispatches (
  id uuid default gen_random_uuid() not null,
  event_id uuid not null,
  channel text default 'health_hour_link'::text not null,
  status text default 'sending'::text not null,
  recipients integer default 0 not null,
  sent_count integer default 0 not null,
  failed_count integer default 0 not null,
  error text,
  started_at timestamp with time zone default now() not null,
  finished_at timestamp with time zone,
  constraint dispatches_event_id_channel_key UNIQUE (event_id, channel),
  constraint dispatches_pkey PRIMARY KEY (id),
  constraint dispatches_status_check CHECK ((status = ANY (ARRAY['sending'::text, 'sent'::text, 'partial'::text, 'failed'::text, 'skipped'::text])))
);

create table if not exists public.donations (
  id uuid default gen_random_uuid() not null,
  provider text not null,
  provider_ref text not null,
  amount_minor bigint not null,
  currency text not null,
  status text default 'pending'::text not null,
  donor_name text,
  donor_email text,
  gift_aid boolean default false not null,
  frequency text default 'one-off'::text not null,
  mode text default 'test'::text not null,
  raw jsonb,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  contact_id uuid,
  constraint donations_mode_check CHECK ((mode = ANY (ARRAY['test'::text, 'live'::text, 'demo'::text]))),
  constraint donations_pkey PRIMARY KEY (id),
  constraint donations_provider_check CHECK ((provider = ANY (ARRAY['stripe'::text, 'paystack'::text, 'demo'::text]))),
  constraint donations_provider_provider_ref_key UNIQUE (provider, provider_ref)
);

create table if not exists public.enquiries (
  id uuid default gen_random_uuid() not null,
  name text not null,
  email text not null,
  phone text,
  topic text,
  message text not null,
  status text default 'new'::text not null,
  created_at timestamp with time zone default now() not null,
  contact_id uuid,
  constraint enquiries_pkey PRIMARY KEY (id),
  constraint enquiries_status_check CHECK ((status = ANY (ARRAY['new'::text, 'in_progress'::text, 'closed'::text])))
);

create table if not exists public.event_categories (
  id uuid default gen_random_uuid() not null,
  slug text not null,
  name text not null,
  description text,
  colour text,
  sort integer default 0 not null,
  active boolean default true not null,
  created_at timestamp with time zone default now() not null,
  constraint event_categories_pkey PRIMARY KEY (id),
  constraint event_categories_slug_key UNIQUE (slug)
);

create table if not exists public.event_registrations (
  id uuid default gen_random_uuid() not null,
  event_id uuid not null,
  contact_id uuid not null,
  status text default 'registered'::text not null,
  registered_at timestamp with time zone default now() not null,
  attended_at timestamp with time zone,
  checkin_token uuid default gen_random_uuid() not null,
  answers jsonb default '{}'::jsonb not null,
  source text,
  created_at timestamp with time zone default now() not null,
  ticket_type_id uuid,
  quantity integer default 1 not null,
  gross_minor bigint default 0 not null,
  discount_minor bigint default 0 not null,
  amount_minor bigint default 0 not null,
  currency text default 'GBP'::text not null,
  discount_code_id uuid,
  payment_status text default 'none'::text not null,
  payment_ref text,
  payment_mode text default 'demo'::text not null,
  approved_at timestamp with time zone,
  constraint event_registrations_payment_status_check CHECK ((payment_status = ANY (ARRAY['none'::text, 'pending'::text, 'paid'::text, 'refunded'::text, 'failed'::text]))),
  constraint event_registrations_pkey PRIMARY KEY (id),
  constraint event_registrations_status_check CHECK ((status = ANY (ARRAY['registered'::text, 'waitlist'::text, 'cancelled'::text, 'attended'::text, 'no_show'::text])))
);

create table if not exists public.event_series (
  id uuid default gen_random_uuid() not null,
  slug text not null,
  title text not null,
  recurrence text default 'annual'::text not null,
  rule jsonb default '{}'::jsonb not null,
  template jsonb default '{}'::jsonb not null,
  auto_rollover boolean default true not null,
  lead_weeks integer default 8 not null,
  is_flagship boolean default false not null,
  zoom_url text,
  active boolean default true not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint event_series_pkey PRIMARY KEY (id),
  constraint event_series_recurrence_check CHECK ((recurrence = ANY (ARRAY['weekly'::text, 'monthly'::text, 'annual'::text, 'none'::text]))),
  constraint event_series_slug_key UNIQUE (slug)
);

create table if not exists public.events (
  id uuid default gen_random_uuid() not null,
  slug text not null,
  title text not null,
  summary text,
  body text,
  topic text,
  starts_at timestamp with time zone not null,
  ends_at timestamp with time zone,
  all_day boolean default false not null,
  venue text,
  address text,
  online_url text,
  registration_url text,
  image text,
  flyer text,
  video_url text,
  category text,
  series_id uuid,
  occurrence_key text,
  is_flagship boolean default false not null,
  speakers jsonb default '[]'::jsonb not null,
  faqs jsonb default '[]'::jsonb not null,
  resources jsonb default '[]'::jsonb not null,
  needs_review text[] default '{}'::text[] not null,
  rolled_from uuid,
  status text default 'published'::text not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  calendar_sync boolean default true not null,
  ticket_label text,
  badge text,
  featured boolean default false not null,
  registration_mode text default 'external'::text not null,
  capacity integer,
  category_id uuid,
  special_info jsonb default '{}'::jsonb not null,
  hosts jsonb default '[]'::jsonb not null,
  banner text,
  highlights jsonb default '[]'::jsonb not null,
  promo jsonb default '[]'::jsonb not null,
  learn_more_url text,
  revenue_target_minor bigint,
  revenue_reported_minor bigint,
  attendance_reported integer,
  contact_email text,
  constraint events_pkey PRIMARY KEY (id),
  constraint events_registration_mode_check CHECK ((registration_mode = ANY (ARRAY['external'::text, 'onsite'::text, 'none'::text]))),
  constraint events_series_id_occurrence_key_key UNIQUE (series_id, occurrence_key),
  constraint events_slug_key UNIQUE (slug),
  constraint events_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'review'::text, 'published'::text, 'cancelled'::text, 'archived'::text])))
);

create table if not exists public.faqs (
  id uuid default gen_random_uuid() not null,
  category text default 'General'::text not null,
  question text not null,
  answer text not null,
  sort integer default 0 not null,
  status text default 'published'::text not null,
  updated_at timestamp with time zone default now() not null,
  constraint faqs_pkey PRIMARY KEY (id),
  constraint faqs_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'published'::text])))
);

create table if not exists public.gallery (
  id uuid default gen_random_uuid() not null,
  image text not null,
  caption text,
  album text,
  sort integer default 0 not null,
  status text default 'published'::text not null,
  updated_at timestamp with time zone default now() not null,
  kind text default 'image'::text not null,
  video_url text,
  event text,
  constraint gallery_kind_check CHECK ((kind = ANY (ARRAY['image'::text, 'video'::text]))),
  constraint gallery_pkey PRIMARY KEY (id),
  constraint gallery_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'published'::text])))
);

create table if not exists public.hh_questions (
  id uuid default gen_random_uuid() not null,
  created_at timestamp with time zone default now() not null,
  question text not null,
  topic text,
  name text,
  notify boolean default false not null,
  status text default 'new'::text not null,
  answered_at timestamp with time zone,
  contact_id uuid,
  email text,
  constraint hh_questions_pkey PRIMARY KEY (id),
  constraint hh_questions_question_check CHECK (((char_length(question) >= 3) AND (char_length(question) <= 2000)))
);

create table if not exists private.import_failed (
  url text not null,
  err text,
  constraint import_failed_pkey PRIMARY KEY (url)
);

create table if not exists private.import_jobs (
  id bigint not null,
  created_at timestamp with time zone default now(),
  done boolean default false,
  constraint import_jobs_pkey PRIMARY KEY (id)
);

create table if not exists private.import_map (
  src text not null,
  dst text not null,
  constraint import_map_pkey PRIMARY KEY (src)
);

create table if not exists public.import_tokens (
  token text not null,
  created_at timestamp with time zone default now(),
  constraint import_tokens_pkey PRIMARY KEY (token)
);

create table if not exists public.jobs (
  id uuid default gen_random_uuid() not null,
  title text not null,
  location text,
  salary text,
  closes_on date,
  apply_url text,
  description text,
  status text default 'published'::text not null,
  updated_at timestamp with time zone default now() not null,
  constraint jobs_pkey PRIMARY KEY (id),
  constraint jobs_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'published'::text])))
);

create table if not exists public.leads (
  id uuid default gen_random_uuid() not null,
  contact_id uuid not null,
  kind text not null,
  pipeline_id uuid,
  stage_id uuid,
  title text not null,
  detail text,
  source text,
  source_detail text,
  value_minor bigint,
  currency text default 'GBP'::text not null,
  owner uuid,
  status text default 'open'::text not null,
  lost_reason text,
  opened_at timestamp with time zone default now() not null,
  closed_at timestamp with time zone,
  next_action_at timestamp with time zone,
  stage_entered_at timestamp with time zone default now() not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint leads_kind_check CHECK ((kind = ANY (ARRAY['partnership'::text, 'volunteer'::text, 'donor'::text, 'funder'::text, 'service'::text, 'media'::text]))),
  constraint leads_pkey PRIMARY KEY (id),
  constraint leads_status_check CHECK ((status = ANY (ARRAY['open'::text, 'won'::text, 'lost'::text])))
);

create table if not exists public.media_assets (
  id uuid default gen_random_uuid() not null,
  path text not null,
  url text not null,
  kind text,
  alt text,
  mime text,
  size bigint,
  created_by uuid,
  created_at timestamp with time zone default now() not null,
  constraint media_assets_pkey PRIMARY KEY (id)
);

create table if not exists public.nav_items (
  id uuid default gen_random_uuid() not null,
  label text not null,
  href text not null,
  parent_id uuid,
  description text,
  image text,
  icon text,
  sort integer default 0 not null,
  visible boolean default true not null,
  updated_at timestamp with time zone default now() not null,
  promo jsonb,
  constraint nav_items_pkey PRIMARY KEY (id)
);

create table if not exists public.page_body_archive (
  id uuid default gen_random_uuid() not null,
  page_path text not null,
  body text,
  note text,
  archived_at timestamp with time zone default now() not null,
  constraint page_body_archive_pkey PRIMARY KEY (id)
);

create table if not exists public.page_drafts (
  page_id uuid not null,
  data jsonb not null,
  updated_at timestamp with time zone default now() not null,
  updated_by uuid,
  updated_by_email text,
  constraint page_drafts_pkey PRIMARY KEY (page_id)
);

create table if not exists public.page_views (
  id bigint default nextval('page_views_id_seq'::regclass) not null,
  path text not null,
  title text,
  ref_host text,
  device text,
  visit_id text,
  visitor_key text,
  event_id uuid,
  at timestamp with time zone default now() not null,
  constraint page_views_pkey PRIMARY KEY (id)
);

create table if not exists public.pages (
  id uuid default gen_random_uuid() not null,
  path text not null,
  kind text default 'page'::text not null,
  section text,
  title text not null,
  eyebrow text,
  summary text,
  body text,
  hero jsonb default '{}'::jsonb not null,
  blocks jsonb default '[]'::jsonb not null,
  icon text,
  image text,
  tags text[] default '{}'::text[] not null,
  cta jsonb default '{}'::jsonb not null,
  seo jsonb default '{}'::jsonb not null,
  status text default 'published'::text not null,
  sort integer default 0 not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  details jsonb default '{}'::jsonb not null,
  published_at timestamp with time zone,
  constraint pages_path_key UNIQUE (path),
  constraint pages_pkey PRIMARY KEY (id),
  constraint pages_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'review'::text, 'published'::text])))
);

create table if not exists public.pages_backup_2026_11_09 (
  id uuid,
  path text,
  kind text,
  section text,
  title text,
  eyebrow text,
  summary text,
  body text,
  hero jsonb,
  blocks jsonb,
  icon text,
  image text,
  tags text[],
  cta jsonb,
  seo jsonb,
  status text,
  sort integer,
  created_at timestamp with time zone,
  updated_at timestamp with time zone,
  details jsonb
);

create table if not exists public.partners (
  id uuid default gen_random_uuid() not null,
  name text not null,
  logo text,
  url text,
  sort integer default 0 not null,
  status text default 'published'::text not null,
  updated_at timestamp with time zone default now() not null,
  logo_scale numeric default 1,
  featured boolean default true,
  constraint partners_pkey PRIMARY KEY (id),
  constraint partners_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'published'::text])))
);

create table if not exists public.people (
  id uuid default gen_random_uuid() not null,
  name text not null,
  role text,
  grp text default 'staff'::text not null,
  department text,
  photo text,
  bio text,
  sort integer default 0 not null,
  status text default 'published'::text not null,
  updated_at timestamp with time zone default now() not null,
  highlight text,
  links jsonb default '[]'::jsonb,
  constraint people_pkey PRIMARY KEY (id),
  constraint people_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'published'::text])))
);

create table if not exists public.pipeline_stages (
  id uuid default gen_random_uuid() not null,
  pipeline_id uuid not null,
  name text not null,
  sort integer default 0 not null,
  is_won boolean default false not null,
  is_lost boolean default false not null,
  sla_days integer,
  created_at timestamp with time zone default now() not null,
  constraint pipeline_stages_pkey PRIMARY KEY (id)
);

create table if not exists public.pipelines (
  id uuid default gen_random_uuid() not null,
  kind text not null,
  name text not null,
  is_default boolean default false not null,
  sort integer default 0 not null,
  created_at timestamp with time zone default now() not null,
  constraint pipelines_pkey PRIMARY KEY (id)
);

create table if not exists public.profiles (
  id uuid not null,
  email text,
  full_name text,
  role text default 'viewer'::text not null,
  created_at timestamp with time zone default now() not null,
  permissions jsonb,
  status text default 'active'::text not null,
  constraint profiles_pkey PRIMARY KEY (id),
  constraint profiles_role_check CHECK ((role = ANY (ARRAY['admin'::text, 'editor'::text, 'crm'::text, 'crm_viewer'::text, 'viewer'::text]))),
  constraint profiles_status_check CHECK ((status = ANY (ARRAY['active'::text, 'suspended'::text])))
);

create table if not exists private.rate_hits (
  bucket text not null,
  key text not null,
  at timestamp with time zone default now() not null
);

create table if not exists public.resources (
  id uuid default gen_random_uuid() not null,
  title text not null,
  kind text default 'report'::text not null,
  category text,
  url text not null,
  cover text,
  summary text,
  published_on date,
  featured boolean default false not null,
  status text default 'published'::text not null,
  sort integer default 0 not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  page_path text,
  constraint resources_kind_check CHECK ((kind = ANY (ARRAY['report'::text, 'press'::text, 'statement'::text, 'flyer'::text, 'guide'::text, 'form'::text, 'video'::text, 'pdf'::text, 'image'::text]))),
  constraint resources_pkey PRIMARY KEY (id),
  constraint resources_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'published'::text])))
);

create table if not exists private.secrets (
  key text not null,
  value text not null,
  constraint secrets_pkey PRIMARY KEY (key)
);

create table if not exists public.segment_members (
  segment_id uuid not null,
  contact_id uuid not null,
  added_at timestamp with time zone default now() not null,
  constraint segment_members_pkey PRIMARY KEY (segment_id, contact_id)
);

create table if not exists public.segments (
  id uuid default gen_random_uuid() not null,
  name text not null,
  description text,
  definition jsonb default '{}'::jsonb not null,
  is_dynamic boolean default true not null,
  created_by uuid,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint segments_pkey PRIMARY KEY (id)
);

create table if not exists public.settings (
  key text not null,
  value jsonb default '{}'::jsonb not null,
  updated_at timestamp with time zone default now() not null,
  constraint settings_pkey PRIMARY KEY (key)
);

create table if not exists public.subscribers (
  id uuid default gen_random_uuid() not null,
  email text not null,
  name text,
  newsletter boolean default false not null,
  health_hour boolean default false not null,
  consent_text text,
  consent_at timestamp with time zone,
  source text,
  unsubscribe_token uuid default gen_random_uuid() not null,
  status text default 'active'::text not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  zoom_reminders boolean default true not null,
  contact_id uuid,
  constraint subscribers_email_key UNIQUE (email),
  constraint subscribers_pkey PRIMARY KEY (id),
  constraint subscribers_status_check CHECK ((status = ANY (ARRAY['active'::text, 'unsubscribed'::text, 'bounced'::text])))
);

create table if not exists public.tasks (
  id uuid default gen_random_uuid() not null,
  title text not null,
  detail text,
  contact_id uuid,
  lead_id uuid,
  assignee uuid,
  due_at timestamp with time zone,
  done_at timestamp with time zone,
  done_by uuid,
  priority text default 'normal'::text not null,
  created_by uuid,
  created_at timestamp with time zone default now() not null,
  constraint tasks_pkey PRIMARY KEY (id),
  constraint tasks_priority_check CHECK ((priority = ANY (ARRAY['low'::text, 'normal'::text, 'high'::text])))
);

create table if not exists public.ticket_types (
  id uuid default gen_random_uuid() not null,
  event_id uuid not null,
  name text not null,
  description text,
  price_minor bigint default 0 not null,
  currency text default 'GBP'::text not null,
  capacity integer,
  sale_starts_at timestamp with time zone,
  sale_ends_at timestamp with time zone,
  requires_approval boolean default false not null,
  min_per_order integer default 1 not null,
  max_per_order integer default 10 not null,
  sort integer default 0 not null,
  active boolean default true not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint ticket_order_range CHECK (((max_per_order >= min_per_order) AND (min_per_order >= 1))),
  constraint ticket_price_nonneg CHECK ((price_minor >= 0)),
  constraint ticket_types_pkey PRIMARY KEY (id)
);

create table if not exists public.translations (
  id bigint generated always as identity not null,
  lang text not null,
  source text not null,
  target text default ''::text not null,
  updated_at timestamp with time zone default now() not null,
  updated_by uuid default auth.uid(),
  constraint translations_lang_check CHECK ((lang ~ '^[a-z]{2,3}(-[A-Za-z]{2,4})?$'::text)),
  constraint translations_lang_source_key UNIQUE (lang, source),
  constraint translations_pkey PRIMARY KEY (id),
  constraint translations_source_check CHECK (((length(source) >= 1) AND (length(source) <= 2000))),
  constraint translations_target_check CHECK ((length(target) <= 4000))
);

create table if not exists public.videos (
  id uuid default gen_random_uuid() not null,
  slug text not null,
  title text not null,
  youtube_id text,
  mp4_url text,
  poster text,
  description text,
  category text,
  sort integer default 0 not null,
  status text default 'published'::text not null,
  updated_at timestamp with time zone default now() not null,
  event text,
  constraint videos_pkey PRIMARY KEY (id),
  constraint videos_slug_key UNIQUE (slug),
  constraint videos_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'published'::text])))
);

create table if not exists public.web_events (
  id bigint default nextval('web_events_id_seq'::regclass) not null,
  kind text not null,
  path text,
  label text,
  visit_id text,
  event_id uuid,
  value_minor bigint,
  meta jsonb default '{}'::jsonb not null,
  at timestamp with time zone default now() not null,
  constraint web_events_pkey PRIMARY KEY (id)
);

alter table public.activities add constraint activities_actor_fkey FOREIGN KEY (actor) REFERENCES profiles(id) ON DELETE SET NULL;
alter table public.activities add constraint activities_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES contacts(id) ON DELETE CASCADE;
alter table public.activities add constraint activities_lead_id_fkey FOREIGN KEY (lead_id) REFERENCES leads(id) ON DELETE SET NULL;
alter table public.campaigns add constraint campaigns_created_by_fkey FOREIGN KEY (created_by) REFERENCES profiles(id) ON DELETE SET NULL;
alter table public.campaigns add constraint campaigns_segment_id_fkey FOREIGN KEY (segment_id) REFERENCES segments(id) ON DELETE SET NULL;
alter table public.delivery_log add constraint delivery_log_dispatch_id_fkey FOREIGN KEY (dispatch_id) REFERENCES dispatches(id) ON DELETE CASCADE;
alter table public.delivery_log add constraint delivery_log_subscriber_id_fkey FOREIGN KEY (subscriber_id) REFERENCES subscribers(id) ON DELETE SET NULL;
alter table public.discount_codes add constraint discount_codes_created_by_fkey FOREIGN KEY (created_by) REFERENCES profiles(id) ON DELETE SET NULL;
alter table public.discount_codes add constraint discount_codes_event_id_fkey FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE;
alter table public.dispatches add constraint dispatches_event_id_fkey FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE;
alter table public.donations add constraint donations_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES contacts(id) ON DELETE SET NULL;
alter table public.enquiries add constraint enquiries_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES contacts(id) ON DELETE SET NULL;
alter table public.event_registrations add constraint event_registrations_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES contacts(id) ON DELETE CASCADE;
alter table public.event_registrations add constraint event_registrations_discount_code_id_fkey FOREIGN KEY (discount_code_id) REFERENCES discount_codes(id) ON DELETE SET NULL;
alter table public.event_registrations add constraint event_registrations_event_id_fkey FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE;
alter table public.event_registrations add constraint event_registrations_ticket_type_id_fkey FOREIGN KEY (ticket_type_id) REFERENCES ticket_types(id) ON DELETE SET NULL;
alter table public.events add constraint events_category_id_fkey FOREIGN KEY (category_id) REFERENCES event_categories(id) ON DELETE SET NULL;
alter table public.events add constraint events_rolled_from_fkey FOREIGN KEY (rolled_from) REFERENCES events(id) ON DELETE SET NULL;
alter table public.events add constraint events_series_id_fkey FOREIGN KEY (series_id) REFERENCES event_series(id) ON DELETE SET NULL;
alter table public.hh_questions add constraint hh_questions_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES contacts(id) ON DELETE SET NULL;
alter table public.leads add constraint leads_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES contacts(id) ON DELETE CASCADE;
alter table public.leads add constraint leads_owner_fkey FOREIGN KEY (owner) REFERENCES profiles(id) ON DELETE SET NULL;
alter table public.leads add constraint leads_pipeline_id_fkey FOREIGN KEY (pipeline_id) REFERENCES pipelines(id) ON DELETE SET NULL;
alter table public.leads add constraint leads_stage_id_fkey FOREIGN KEY (stage_id) REFERENCES pipeline_stages(id) ON DELETE SET NULL;
alter table public.nav_items add constraint nav_items_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES nav_items(id) ON DELETE CASCADE;
alter table public.page_drafts add constraint page_drafts_page_id_fkey FOREIGN KEY (page_id) REFERENCES pages(id) ON DELETE CASCADE;
alter table public.page_views add constraint page_views_event_id_fkey FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE SET NULL;
alter table public.pipeline_stages add constraint pipeline_stages_pipeline_id_fkey FOREIGN KEY (pipeline_id) REFERENCES pipelines(id) ON DELETE CASCADE;
alter table public.profiles add constraint profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.segment_members add constraint segment_members_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES contacts(id) ON DELETE CASCADE;
alter table public.segment_members add constraint segment_members_segment_id_fkey FOREIGN KEY (segment_id) REFERENCES segments(id) ON DELETE CASCADE;
alter table public.segments add constraint segments_created_by_fkey FOREIGN KEY (created_by) REFERENCES profiles(id) ON DELETE SET NULL;
alter table public.subscribers add constraint subscribers_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES contacts(id) ON DELETE SET NULL;
alter table public.tasks add constraint tasks_assignee_fkey FOREIGN KEY (assignee) REFERENCES profiles(id) ON DELETE SET NULL;
alter table public.tasks add constraint tasks_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES contacts(id) ON DELETE CASCADE;
alter table public.tasks add constraint tasks_created_by_fkey FOREIGN KEY (created_by) REFERENCES profiles(id) ON DELETE SET NULL;
alter table public.tasks add constraint tasks_done_by_fkey FOREIGN KEY (done_by) REFERENCES profiles(id) ON DELETE SET NULL;
alter table public.tasks add constraint tasks_lead_id_fkey FOREIGN KEY (lead_id) REFERENCES leads(id) ON DELETE CASCADE;
alter table public.ticket_types add constraint ticket_types_event_id_fkey FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE;
alter table public.web_events add constraint web_events_event_id_fkey FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS activities_kind_idx ON public.activities USING btree (kind, occurred_at DESC);
CREATE INDEX IF NOT EXISTS activities_lead_idx ON public.activities USING btree (lead_id, occurred_at DESC);
CREATE INDEX IF NOT EXISTS activities_contact_idx ON public.activities USING btree (contact_id, occurred_at DESC);
CREATE INDEX IF NOT EXISTS activities_actor_idx ON public.activities USING btree (actor, occurred_at DESC);
CREATE INDEX IF NOT EXISTS contacts_last_seen_idx ON public.contacts USING btree (last_seen_at DESC);
CREATE UNIQUE INDEX contacts_email_key_uidx ON public.contacts USING btree (email_key);
CREATE INDEX IF NOT EXISTS contacts_tags_idx ON public.contacts USING gin (tags);
CREATE INDEX IF NOT EXISTS content_versions_row ON public.content_versions USING btree (tbl, row_id, at DESC);
CREATE UNIQUE INDEX discount_codes_key_uidx ON public.discount_codes USING btree (code_key);
CREATE INDEX IF NOT EXISTS donations_contact_idx ON public.donations USING btree (contact_id);
CREATE INDEX IF NOT EXISTS enquiries_contact_idx ON public.enquiries USING btree (contact_id);
CREATE INDEX IF NOT EXISTS event_registrations_contact_idx ON public.event_registrations USING btree (contact_id);
CREATE UNIQUE INDEX event_registrations_once_idx ON public.event_registrations USING btree (event_id, contact_id);
CREATE INDEX IF NOT EXISTS event_reg_ticket_idx ON public.event_registrations USING btree (ticket_type_id);
CREATE INDEX IF NOT EXISTS event_registrations_event_idx ON public.event_registrations USING btree (event_id, status);
CREATE INDEX IF NOT EXISTS events_starts_idx ON public.events USING btree (starts_at);
CREATE INDEX IF NOT EXISTS hh_questions_contact_idx ON public.hh_questions USING btree (contact_id);
CREATE INDEX IF NOT EXISTS hh_questions_created_idx ON public.hh_questions USING btree (created_at DESC);
CREATE INDEX IF NOT EXISTS leads_contact_idx ON public.leads USING btree (contact_id);
CREATE INDEX IF NOT EXISTS leads_owner_idx ON public.leads USING btree (owner) WHERE (status = 'open'::text);
CREATE INDEX IF NOT EXISTS leads_stage_idx ON public.leads USING btree (stage_id);
CREATE INDEX IF NOT EXISTS leads_kind_idx ON public.leads USING btree (kind, status);
CREATE INDEX IF NOT EXISTS leads_source_idx ON public.leads USING btree (source);
CREATE INDEX IF NOT EXISTS page_body_archive_path_idx ON public.page_body_archive USING btree (page_path, archived_at DESC);
CREATE INDEX IF NOT EXISTS page_views_event_idx ON public.page_views USING btree (event_id, at DESC);
CREATE INDEX IF NOT EXISTS page_views_visit_idx ON public.page_views USING btree (visit_id);
CREATE INDEX IF NOT EXISTS page_views_path_idx ON public.page_views USING btree (path, at DESC);
CREATE INDEX IF NOT EXISTS page_views_at_idx ON public.page_views USING btree (at DESC);
CREATE INDEX IF NOT EXISTS pages_kind_idx ON public.pages USING btree (kind, sort);
CREATE INDEX IF NOT EXISTS pipeline_stages_pipeline_idx ON public.pipeline_stages USING btree (pipeline_id, sort);
CREATE INDEX IF NOT EXISTS rate_hits_lookup ON private.rate_hits USING btree (bucket, key, at DESC);
CREATE INDEX IF NOT EXISTS resources_page_path_idx ON public.resources USING btree (page_path);
CREATE INDEX IF NOT EXISTS subscribers_contact_idx ON public.subscribers USING btree (contact_id);
CREATE INDEX IF NOT EXISTS tasks_contact_idx ON public.tasks USING btree (contact_id);
CREATE INDEX IF NOT EXISTS tasks_assignee_idx ON public.tasks USING btree (assignee, due_at) WHERE (done_at IS NULL);
CREATE INDEX IF NOT EXISTS ticket_types_event_idx ON public.ticket_types USING btree (event_id, sort);
CREATE INDEX IF NOT EXISTS web_events_kind_idx ON public.web_events USING btree (kind, at DESC);
CREATE INDEX IF NOT EXISTS web_events_event_idx ON public.web_events USING btree (event_id, at DESC);
