-- CAHN CRM · Extensions, schemas, sequences
-- Exported from Supabase project bqeaazdsuykkhclpmnbm on 2026-11-28 (schema only, no data).
set check_function_bodies = off;
set search_path = public, extensions;

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema public;
create schema if not exists private;

create sequence if not exists public.content_versions_id_seq;
create sequence if not exists public.backups_id_seq;
create sequence if not exists public.activities_id_seq;
create sequence if not exists public.page_views_id_seq;
create sequence if not exists public.web_events_id_seq;
