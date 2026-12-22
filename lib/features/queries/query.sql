-- 1. Master list of all 9 descriptive powers
CREATE TABLE IF NOT EXISTS public.powers (
  id SMALLINT PRIMARY KEY,
  power_name TEXT NOT NULL UNIQUE,
  description TEXT NOT NULL
);

INSERT INTO public.powers (id, power_name, description) VALUES
  (1, 'can_request_single_slot',    'Send single-slot room booking requests'),
  (2, 'can_approve_requests',       'Approve or reject requests and offer alternate rooms'),
  (3, 'can_direct_allot',           'Directly allot rooms/timetables using the allocation API'),
  (4, 'can_request_weekly_tt',      'Request weekly timetable slots and weekly class removal'),
  (5, 'can_upload_weekly_tt',       'Upload and bulk-approve weekly timetable slots'),
  (6, 'can_toggle_own_allotment',   'Toggle ON/OFF for a date where incharge_person_id matches'),
  (7, 'can_master_override',        'Apply Exam / Institute master overrides (blocks rooms)'),
  (8, 'can_view_organizer_details', 'View private organizer, course, and in-charge details'),
  (9, 'can_delete_allotment',       'Delete or cancel scheduled classes (incl. date ranges)')
ON CONFLICT (id) DO NOTHING;

-- 2. Academic departments (e.g., CSE, ECE, MECH)
CREATE TABLE IF NOT EXISTS public.departments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL UNIQUE
);

-- 3. Academic sections linked to a department
CREATE TABLE IF NOT EXISTS public.sections (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  department_id UUID NOT NULL REFERENCES public.departments(id) ON DELETE RESTRICT,
  year SMALLINT NOT NULL CHECK (year BETWEEN 1 AND 5),
  semester SMALLINT NOT NULL CHECK (semester BETWEEN 1 AND 10),
  section_name TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (department_id, year, semester, section_name)
);

-- 4. CR profiles (includes approval status + power_ids)
CREATE TABLE IF NOT EXISTS public.cr_profiles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  section_id UUID NOT NULL REFERENCES public.sections(id) ON DELETE RESTRICT,
  code TEXT UNIQUE,
  power_ids SMALLINT[] NOT NULL DEFAULT ARRAY[1, 4, 6, 9]::SMALLINT[],
  status TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 5. Professor profiles
CREATE TABLE IF NOT EXISTS public.professor_profiles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  department_id UUID NOT NULL REFERENCES public.departments(id) ON DELETE RESTRICT,
  designation TEXT,
  code TEXT UNIQUE,
  power_ids SMALLINT[] NOT NULL DEFAULT ARRAY[1, 6, 9]::SMALLINT[],
  status TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 6. Admin profiles
CREATE TABLE IF NOT EXISTS public.admin_profiles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code TEXT UNIQUE,
  power_ids SMALLINT[] NOT NULL DEFAULT ARRAY[2, 3, 5, 7, 8, 9]::SMALLINT[],
  status TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 7. Student profiles (ties normal students to a section for viewing timetables)
CREATE TABLE IF NOT EXISTS public.student_profiles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  section_id UUID NOT NULL REFERENCES public.sections(id) ON DELETE RESTRICT,
  code TEXT UNIQUE,
  power_ids SMALLINT[] NOT NULL DEFAULT '{}'::SMALLINT[],
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 8. Central persons table (links auth login + optional role profiles)
CREATE TABLE IF NOT EXISTS public.persons (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  auth_user_id UUID UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  email TEXT NOT NULL UNIQUE,
  phone TEXT,
  cr_profile_id UUID UNIQUE REFERENCES public.cr_profiles(id) ON DELETE SET NULL,
  professor_profile_id UUID UNIQUE REFERENCES public.professor_profiles(id) ON DELETE SET NULL,
  admin_profile_id UUID UNIQUE REFERENCES public.admin_profiles(id) ON DELETE SET NULL,
  student_profile_id UUID UNIQUE REFERENCES public.student_profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);


-- ============================================================
-- GROUP 2 · ROOMS
-- ============================================================
CREATE TABLE IF NOT EXISTS public.rooms (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_code TEXT NOT NULL,
  floor_number SMALLINT NOT NULL CHECK (floor_number BETWEEN 0 AND 5),
  building TEXT NOT NULL DEFAULT 'CRC',
  capacity INTEGER NOT NULL DEFAULT 60 CHECK (capacity > 0),
  is_active_permanent BOOLEAN NOT NULL DEFAULT true,
  maintenance_note TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (building, room_code)
);

-- ============================================================
-- GROUP 3 · SCHEDULES, DATED SLOTS & MASTER OVERRIDES
-- ============================================================
CREATE TABLE IF NOT EXISTS public.weekly_allotments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id UUID NOT NULL REFERENCES public.rooms(id) ON DELETE RESTRICT,
  day_of_week SMALLINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
  start_time TIME NOT NULL,
  end_time TIME NOT NULL CHECK (end_time > start_time),
  course_or_subject TEXT NOT NULL,
  section_id UUID NOT NULL REFERENCES public.sections(id) ON DELETE RESTRICT,
  incharge_person_id UUID NOT NULL REFERENCES public.persons(id) ON DELETE RESTRICT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_by UUID NOT NULL REFERENCES public.persons(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.scheduled_slots (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id UUID NOT NULL REFERENCES public.rooms(id) ON DELETE RESTRICT,
  slot_date DATE NOT NULL,
  start_time TIME NOT NULL,
  end_time TIME NOT NULL CHECK (end_time > start_time),
  source_type TEXT NOT NULL CHECK (source_type IN ('WEEKLY', 'SINGLE')),
  weekly_allotment_id UUID REFERENCES public.weekly_allotments(id) ON DELETE CASCADE,
  course_or_purpose TEXT NOT NULL,
  section_id UUID REFERENCES public.sections(id) ON DELETE SET NULL,
  incharge_person_id UUID NOT NULL REFERENCES public.persons(id) ON DELETE RESTRICT,
  organizer_person_id UUID NOT NULL REFERENCES public.persons(id) ON DELETE RESTRICT,
  is_toggled_off BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (weekly_allotment_id, slot_date)
);

CREATE TABLE IF NOT EXISTS public.master_overrides (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id UUID NOT NULL REFERENCES public.rooms(id) ON DELETE CASCADE,
  start_date DATE NOT NULL,
  end_date DATE NOT NULL CHECK (end_date >= start_date),
  start_time TIME NOT NULL,
  end_time TIME NOT NULL CHECK (end_time > start_time),
  reason TEXT NOT NULL,
  created_by UUID NOT NULL REFERENCES public.persons(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ============================================================
-- GROUP 4 · REQUESTS (WEEKLY TIMETABLE & SINGLE-SLOT)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.requests_weekly_tt (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  batch_id UUID,
  request_type TEXT NOT NULL DEFAULT 'ADD' CHECK (request_type IN ('ADD', 'REMOVE')),
  target_weekly_allotment_id UUID REFERENCES public.weekly_allotments(id) ON DELETE SET NULL,
  requester_person_id UUID NOT NULL REFERENCES public.persons(id) ON DELETE CASCADE,
  room_id UUID NOT NULL REFERENCES public.rooms(id) ON DELETE RESTRICT,
  section_id UUID NOT NULL REFERENCES public.sections(id) ON DELETE RESTRICT,
  incharge_person_id UUID NOT NULL REFERENCES public.persons(id) ON DELETE RESTRICT,
  day_of_week SMALLINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
  start_time TIME NOT NULL,
  end_time TIME NOT NULL CHECK (end_time > start_time),
  course_or_subject TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
  reviewed_by UUID REFERENCES public.persons(id) ON DELETE SET NULL,
  remark TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.requests_singleslot (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  requester_person_id UUID NOT NULL REFERENCES public.persons(id) ON DELETE CASCADE,
  room_id UUID NOT NULL REFERENCES public.rooms(id) ON DELETE RESTRICT,
  section_id UUID REFERENCES public.sections(id) ON DELETE SET NULL,
  incharge_person_id UUID NOT NULL REFERENCES public.persons(id) ON DELETE RESTRICT,
  target_date DATE NOT NULL,
  start_time TIME NOT NULL,
  end_time TIME NOT NULL CHECK (end_time > start_time),
  purpose TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'PENDING' CHECK (
    status IN ('PENDING', 'APPROVED', 'REJECTED', 'ALT_ROOM_OFFERED', 'ALT_ACCEPTED')
  ),
  suggested_room_id UUID REFERENCES public.rooms(id) ON DELETE SET NULL,
  parent_request_id UUID REFERENCES public.requests_singleslot(id) ON DELETE SET NULL,
  reviewed_by UUID REFERENCES public.persons(id) ON DELETE SET NULL,
  remark TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ============================================================
-- GROUP 5 · AUDIT LOGS & NOTIFICATIONS
-- ============================================================
CREATE TABLE IF NOT EXISTS public.audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_person_id UUID REFERENCES public.persons(id) ON DELETE SET NULL,
  action_type TEXT NOT NULL,
  target_table TEXT NOT NULL,
  target_id UUID,
  details JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id UUID NOT NULL REFERENCES public.persons(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  related_table TEXT,
  related_id UUID,
  is_read BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.user_device_tokens (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id UUID NOT NULL REFERENCES public.persons(id) ON DELETE CASCADE,
  fcm_token TEXT NOT NULL UNIQUE,
  platform TEXT NOT NULL CHECK (platform IN ('android', 'ios', 'web')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ============================================================
-- PERFORMANCE INDEXES
-- ============================================================
CREATE INDEX IF NOT EXISTS idx_scheduled_slots_lookup
  ON public.scheduled_slots (slot_date, room_id, start_time, end_time);

CREATE INDEX IF NOT EXISTS idx_scheduled_slots_incharge
  ON public.scheduled_slots (incharge_person_id, slot_date);

CREATE INDEX IF NOT EXISTS idx_weekly_allotments_day_active
  ON public.weekly_allotments (day_of_week, is_active);

CREATE INDEX IF NOT EXISTS idx_master_overrides_room_dates
  ON public.master_overrides (room_id, start_date, end_date);

CREATE INDEX IF NOT EXISTS idx_req_single_status_date
  ON public.requests_singleslot (status, target_date);

CREATE INDEX IF NOT EXISTS idx_req_single_requester
  ON public.requests_singleslot (requester_person_id);

CREATE INDEX IF NOT EXISTS idx_req_weekly_status_batch
  ON public.requests_weekly_tt (status, batch_id);

CREATE INDEX IF NOT EXISTS idx_notifications_person_unread
  ON public.notifications (person_id, is_read, created_at DESC);



-- 1. Add short_code to departments
ALTER TABLE public.departments
  ADD COLUMN IF NOT EXISTS short_code TEXT UNIQUE;

-- 2. Allow Floor 6 in rooms (0..6 instead of 0..5)
ALTER TABLE public.rooms
  DROP CONSTRAINT IF EXISTS rooms_floor_number_check;

ALTER TABLE public.rooms
  ADD CONSTRAINT rooms_floor_number_check CHECK (floor_number BETWEEN 0 AND 6);

-- 3. Seed all 14 VNIT Departments / Programmes
INSERT INTO public.departments (short_code, name) VALUES
  ('CSE',    'Computer Science & Engineering'),
  ('CSE-AI', 'Computer Science & Engineering (AI & Data Science)'),
  ('ECE',    'Electronics & Communication Engineering'),
  ('VLSI',   'Electronics Engineering (VLSI Design and Technology)'),
  ('EEE',    'Electrical & Electronics Engineering'),
  ('MECH',   'Mechanical Engineering'),
  ('CIV',    'Civil Engineering'),
  ('CHEM',   'Chemical Engineering'),
  ('CT-BT',  'Chemical Technology (Bioprocess Technology)'),
  ('MME',    'Metallurgical & Materials Engineering'),
  ('MIN',    'Mining Engineering'),
  ('EP',     'Engineering Physics'),
  ('MNC',    'Mathematics & Computing'),
  ('ARCH',   'Architecture & Planning')
ON CONFLICT (name) DO UPDATE SET short_code = EXCLUDED.short_code;

-- 4. Seed all 28 CRC Rooms (Floors 0 to 6, rooms x-1 to x-4)
INSERT INTO public.rooms (building, room_code, floor_number, capacity)
SELECT
  'CRC',
  f || '-' || r,
  f,
  60
FROM generate_series(0, 6) AS f
CROSS JOIN generate_series(1, 4) AS r
ON CONFLICT (building, room_code) DO NOTHING;

-- 5. Seed Sections per Department (2 sections A/B for larger branches, 1 section A for smaller)
--    Creates Years 1..4 (Semesters 1..8) for all branches + Year 5 (Semesters 9..10) for ARCH
WITH branch_config (short_code, sec_count, max_year) AS (
  VALUES
    ('CSE',    2, 4),
    ('CSE-AI', 1, 4),
    ('ECE',    2, 4),
    ('VLSI',   1, 4),
    ('EEE',    2, 4),
    ('MECH',   2, 4),
    ('CIV',    2, 4),
    ('CHEM',   2, 4),
    ('CT-BT',  1, 4),
    ('MME',    2, 4),
    ('MIN',    1, 4),
    ('EP',     1, 4),
    ('MNC',    1, 4),
    ('ARCH',   2, 5)
)
INSERT INTO public.sections (department_id, year, semester, section_name)
SELECT
  d.id,
  y,
  s,
  sec
FROM branch_config bc
JOIN public.departments d ON d.short_code = bc.short_code
CROSS JOIN LATERAL generate_series(1, bc.max_year) AS y
CROSS JOIN LATERAL (VALUES (y * 2 - 1), (y * 2)) AS sem(s)
CROSS JOIN LATERAL (
  SELECT unnest(CASE WHEN bc.sec_count = 2 THEN ARRAY['A','B'] ELSE ARRAY['A'] END) AS sec
) AS secs
ON CONFLICT (department_id, year, semester, section_name) DO NOTHING;

ALTER TABLE public.powers               DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.departments          DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.sections             DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.cr_profiles          DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.professor_profiles   DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_profiles       DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_profiles     DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.persons              DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.rooms                DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.weekly_allotments    DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.scheduled_slots      DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.master_overrides     DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.requests_weekly_tt   DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.requests_singleslot  DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs           DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications        DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_device_tokens   DISABLE ROW LEVEL SECURITY;




-- 1. Replace all 9 powers with exact feature/action powers
INSERT INTO public.powers (id, power_name, description) VALUES
  (1, 'view_today_schedule',      'Page A: View today''s classes and all rooms grid'),
  (2, 'find_available_room',      'Page B: Search free rooms across a time window'),
  (3, 'manage_my_classes',        'Page M: View own classes and toggle ON/OFF or cancel range'),
  (4, 'request_single_slot',      'Page T (Ts): Send single-slot room booking requests'),
  (5, 'request_weekly_timetable', 'Page T (Tb): Submit and edit weekly timetable requests'),
  (6, 'approve_requests',         'Page R: Approve, reject, or offer alternate rooms'),
  (7, 'direct_allot',             'Page DA: Directly allot single or weekly slots'),
  (8, 'master_override',          'Page MO: Block rooms with override, cancel slots & notify'),
  (9, 'admin_delete_maintenance', 'Admin: Directly delete allotments & toggle room maintenance')
ON CONFLICT (id) DO UPDATE
SET power_name  = EXCLUDED.power_name,
    description = EXCLUDED.description;

-- 2. Update default power_ids on each role profile table
ALTER TABLE public.student_profiles
  ALTER COLUMN power_ids SET DEFAULT ARRAY[1, 2, 3]::SMALLINT[];

ALTER TABLE public.cr_profiles
  ALTER COLUMN power_ids SET DEFAULT ARRAY[1, 2, 3, 4, 5]::SMALLINT[];

ALTER TABLE public.professor_profiles
  ALTER COLUMN power_ids SET DEFAULT ARRAY[1, 2, 3, 4]::SMALLINT[];

ALTER TABLE public.admin_profiles
  ALTER COLUMN power_ids SET DEFAULT ARRAY[1, 2, 3, 4, 5, 6, 7, 8, 9]::SMALLINT[];


--for the email notifications

INSERT INTO public.notifications (person_id, title, body)
SELECT
  id,
  'CRC Gmail Test',
  'Your Google Apps Script + Supabase email pipeline is working!'
FROM public.persons
WHERE email = 'bavadhanesangrampersonal@gmail.com'
LIMIT 1;

// change hte mail of admin to  my mail_id




-- 1. Register Powers 13 & 14
INSERT INTO public.powers (id, power_name, description) VALUES
  (13, 'change_email',       'Update own email address in persons table'),
  (14, 'change_access_code', 'Update own CR / Professor / Admin login code')
ON CONFLICT (id) DO UPDATE
SET power_name  = EXCLUDED.power_name,
    description = EXCLUDED.description;

-- 2. Grant Powers 13 & 14 to existing profiles & update defaults
DO $$
DECLARE
  p SMALLINT;
BEGIN
  FOREACH p IN ARRAY ARRAY[13, 14]::SMALLINT[] LOOP
    UPDATE public.student_profiles
      SET power_ids = array_append(power_ids, p) WHERE NOT (p = ANY(power_ids));
    UPDATE public.cr_profiles
      SET power_ids = array_append(power_ids, p) WHERE NOT (p = ANY(power_ids));
    UPDATE public.professor_profiles
      SET power_ids = array_append(power_ids, p) WHERE NOT (p = ANY(power_ids));
    UPDATE public.admin_profiles
      SET power_ids = array_append(power_ids, p) WHERE NOT (p = ANY(power_ids));
  END LOOP;
END $$;

ALTER TABLE public.student_profiles
  ALTER COLUMN power_ids SET DEFAULT ARRAY[1,2,3,4,5,6,7,8,9,10,11,12,13,14]::SMALLINT[];
ALTER TABLE public.cr_profiles
  ALTER COLUMN power_ids SET DEFAULT ARRAY[1,2,3,4,5,6,7,8,9,10,11,12,13,14]::SMALLINT[];
ALTER TABLE public.professor_profiles
  ALTER COLUMN power_ids SET DEFAULT ARRAY[1,2,3,4,5,6,7,8,9,10,11,12,13,14]::SMALLINT[];
ALTER TABLE public.admin_profiles
  ALTER COLUMN power_ids SET DEFAULT ARRAY[1,2,3,4,5,6,7,8,9,10,11,12,13,14]::SMALLINT[];


  // disabling the 7 day rool in supabse ,a nd giving it to githib
  