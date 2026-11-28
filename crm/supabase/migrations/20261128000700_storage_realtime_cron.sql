-- CAHN CRM · Storage bucket, realtime, scheduled jobs
-- Exported from Supabase project bqeaazdsuykkhclpmnbm on 2026-11-28 (schema only, no data).
set check_function_bodies = off;
set search_path = public, extensions;

insert into storage.buckets (id, name, public) values ('media', 'media', true) on conflict (id) do nothing;

do $p$ begin
  begin alter publication supabase_realtime add table public.subscribers; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.event_registrations; exception when duplicate_object then null; end;
end $p$;

-- Scheduled jobs (pg_cron). Safe to re-run: unschedules by name first.
do $c$ declare j text; begin
  foreach j in array array['cahn-health-hour-tick','cahn-scheduler','cahn-daily-backup','cahn-retention','cahn-event-rollover'] loop
    perform cron.unschedule(j) where exists (select 1 from cron.job where jobname = j);
  end loop;
end $c$;
select cron.schedule('cahn-health-hour-tick', '* * * * *',  'select private.health_hour_tick()');
select cron.schedule('cahn-scheduler',        '7 * * * *',  'select private.run_scheduler()');
select cron.schedule('cahn-daily-backup',     '23 3 * * *', 'select private.snapshot()');
select cron.schedule('cahn-retention',        '41 3 * * *', 'select private.apply_retention()');
select cron.schedule('cahn-event-rollover',   '20 3 * * *', 'select public.roll_events(false); select public.publish_due_occurrences(false);');
