# CAHN CRM — database and back end

This folder is the CAHN CRM back end as it runs today on Supabase project `bqeaazdsuykkhclpmnbm`. It was exported on 28 November 2026.

It contains **structure and code only**. There are no contacts, registrations or other records in it, and no passwords or API keys.

## What's inside

```
supabase/
  config.toml                 CLI settings and edge-function auth
  migrations/                 the full database, in the order it must be built
    …000000_extensions        pg_cron, pg_net, the private schema, sequences
    …000100_tables            51 tables (public and private), foreign keys, indexes
    …000200_functions         PL/pgSQL functions: RPCs, CRM logic, scheduler, triggers
    …000300_views_sql_fns     12 views and the SQL-language functions
    …000400_function_grants   who may call each function (anon / authenticated / service_role)
    …000500_triggers          59 triggers, including on_auth_user_created
    …000600_rls_policies      row level security on every table, 93 policies
    …000700_storage_realtime  'media' bucket, realtime on registrations and subscribers, 5 cron jobs
  functions/
    admin-users/              create staff accounts and change roles (admins only)
    ics/                      public calendar feeds (Health Hour, flagship, single event)
    sitemap/                  sitemap.xml and robots.txt
    import-media/             one-off copier of cahn.org.uk files into Storage
admin-screens/                CMS screens for the CRM: live tracker, social engagement, events, globe editor
.env.example                  the variables you need (fill in a local .env, never commit it)
```

These migrations were test-run on a blank Postgres 16 with stand-ins for Supabase's built-in schemas, and they built with no errors.

## Main CRM building blocks

| Area | Tables | Key functions |
|---|---|---|
| People | contacts, leads, people, profiles, activities | crm_resolve_contact, crm_link_contact, crm_submit_interest |
| Pipelines | pipelines, pipeline_stages, cards, tasks | crm_log_stage_change, crm_can, crm_role_grants |
| Events | events, event_series, event_registrations, ticket_types, discount_codes | crm_register_for_event, quote_registration, roll_events, publish_due_occurrences |
| Health Hour | subscribers, dispatches, delivery_log, hh_questions | health_hour_tick, server_claim_health_hour, server_finish_dispatch |
| Tracking | page_views, web_events | track_view, track_event |
| Reporting | — | admin_live_tracker, admin_live_summary, admin_social_performance, admin_event_performance |
| Fundraising | donations, campaigns | server_record_donation |
| Safety | audit_log, auth_events, backups, content_versions | snapshot, apply_retention, restore_version |

Access is checked inside the database through `is_admin()`, `is_editor()`, `can_edit()` and `crm_can()`. Staff roles are admin, editor and viewer, stored in `profiles.role`.

## Use it with the live project

You need Node and Docker installed.

```bash
npx supabase login
npx supabase link --project-ref bqeaazdsuykkhclpmnbm
npx supabase migration list          # see what the live project already has
```

The live database already has all of this. **Do not run `db push` against it without checking first.** Mark these files as already applied:

```bash
npx supabase migration repair --status applied 20261128000000 20261128000100 20261128000200 20261128000300 20261128000400 20261128000500 20261128000600 20261128000700
```

From then on, make every change as a new file. Create one with `npx supabase migration new <name>`, then run `npx supabase db push`.

## Build a fresh copy (staging, or a new project)

```bash
npx supabase start                   # local stack in Docker
npx supabase db reset                # builds everything from migrations/
npx supabase functions serve         # runs the edge functions locally
```

To use a new cloud project, link to it and run `npx supabase db push`, then `npx supabase functions deploy`.

### After building, set these by hand. They hold secrets, so they aren't in the files.

1. **Private settings**, in the SQL editor:
   ```sql
   insert into private.config  (key, value) values ('site_url', 'https://cahn-redesign.vercel.app');
   insert into private.secrets (key, value) values ('cron',   '<long random string>'),
                                                   ('server', '<long random string>');
   ```
   Each value must be at least 24 characters. Use the same strings in the website's server environment.
2. **Edge function secrets:** `SUPABASE_URL`, `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY` are supplied automatically on Supabase.
3. **The first admin:** sign up once, then run `update public.profiles set role = 'admin' where email = '<you>';`
4. **Content and records:** to copy real data, run `npx supabase db dump --data-only -f data.sql` against the live project. Keep that file out of Git, because it contains personal data.

## Putting it in GitHub

In this repo the CRM lives in `crm/`. Run the Supabase commands from inside `crm/` (`cd crm`). `crm/` is excluded from the Next.js type-check because the edge functions are Deno code. Commit `.env.example`, but never `.env`.

`ig-import-once` is retired and can be deleted (`npx supabase functions delete ig-import-once`).
