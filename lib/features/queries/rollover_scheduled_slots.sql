-- ============================================================
-- CRC Smart Classroom: Daily 7-Day `scheduled_slots` Rollover
-- Run this ONCE in Supabase Dashboard -> SQL Editor.
-- It schedules itself via pg_cron to run every night at 00:00 IST (18:30 UTC).
-- ============================================================

-- 1. Enable pg_cron extension
CREATE EXTENSION IF NOT EXISTS pg_cron;

-- 2. Rollover function (uses IST timezone)
CREATE OR REPLACE FUNCTION public.rollover_scheduled_slots()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today          DATE := (now() AT TIME ZONE 'Asia/Kolkata')::DATE;
  v_day7           DATE := v_today + 6; -- 7-day window: today .. today + 6
  v_deleted_count  INT  := 0;
  v_inserted_count INT  := 0;
BEGIN
  -- Step A: Remove expired past dates from scheduled_slots
  DELETE FROM public.scheduled_slots
  WHERE slot_date < v_today;
  GET DIAGNOSTICS v_deleted_count = ROW_COUNT;

  -- Step B: Copy active weekly_allotments matching Day +7 into scheduled_slots
  -- PostgreSQL ISODOW: 1 = Mon .. 7 = Sun (matches weekly_allotments.day_of_week)
  INSERT INTO public.scheduled_slots (
    room_id,
    slot_date,
    start_time,
    end_time,
    source_type,
    weekly_allotment_id,
    course_or_purpose,
    section_id,
    incharge_person_ids,
    organizer_person_id,
    is_toggled_off
  )
  SELECT
    wa.room_id,
    v_day7,
    wa.start_time,
    wa.end_time,
    'WEEKLY',
    wa.id,
    wa.course_or_subject,
    wa.section_id,
    wa.incharge_person_ids,
    wa.created_by,
    false
  FROM public.weekly_allotments wa
  WHERE wa.is_active = true
    AND wa.day_of_week = EXTRACT(ISODOW FROM v_day7)::SMALLINT
    -- Skip if blocked by an active master override for that room/date/time
    AND NOT EXISTS (
      SELECT 1
      FROM public.master_overrides mo
      WHERE mo.room_id = wa.room_id
        AND v_day7 BETWEEN mo.start_date AND mo.end_date
        AND mo.start_time < wa.end_time
        AND mo.end_time   > wa.start_time
    )
  ON CONFLICT (weekly_allotment_id, slot_date) DO NOTHING;
  GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

  RETURN jsonb_build_object(
    'today_ist', v_today,
    'filled_date', v_day7,
    'deleted_past_slots', v_deleted_count,
    'inserted_weekly_slots', v_inserted_count
  );
END;
$$;

-- 3. Safely replace any existing job with the same name and schedule at 00:00 IST (18:30 UTC)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'crc-daily-rollover-ist') THEN
    PERFORM cron.unschedule('crc-daily-rollover-ist');
  END IF;
END $$;

SELECT cron.schedule(
  'crc-daily-rollover-ist',
  '30 18 * * *',
  $$SELECT public.rollover_scheduled_slots();$$
);

-- ============================================================
-- Optional manual test & status queries (run individually if needed):
--
--   SELECT public.rollover_scheduled_slots();
--   SELECT * FROM cron.job WHERE jobname = 'crc-daily-rollover-ist';
--   SELECT * FROM cron.job_run_details ORDER BY start_time DESC LIMIT 10;
-- ============================================================
