/*
  # Complete Database Schema Fix for AcademiComeback
  
  This file consolidates all necessary migrations to fix the missing tables error.
  Run this in your Supabase SQL Editor.
*/

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create profiles table
CREATE TABLE IF NOT EXISTS profiles (
  id uuid REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  full_name text,
  email text,
  avatar_url text,
  total_points integer DEFAULT 0,
  rank text DEFAULT 'Beginner',
  achievements text[] DEFAULT '{}',
  university text,
  major text,
  year text,
  location text,
  bio text,
  revenuecat_id text,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- Create rooms table
CREATE TABLE IF NOT EXISTS rooms (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  code text UNIQUE NOT NULL,
  description text NOT NULL,
  tags text[] DEFAULT '{}',
  admin_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  max_members integer DEFAULT 10,
  is_private boolean DEFAULT false,
  is_active boolean DEFAULT true,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- Create room_members table
CREATE TABLE IF NOT EXISTS room_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id uuid REFERENCES rooms(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  joined_at timestamptz DEFAULT now(),
  last_seen timestamptz DEFAULT now(),
  is_online boolean DEFAULT false,
  UNIQUE(room_id, user_id)
);

-- Create tasks table
CREATE TABLE IF NOT EXISTS tasks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id uuid REFERENCES rooms(id) ON DELETE CASCADE NOT NULL,
  title text NOT NULL,
  description text DEFAULT '',
  duration integer DEFAULT 30,
  assignee_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  status text DEFAULT 'pending' CHECK (status IN ('pending', 'in-progress', 'in-review', 'completed')),
  order_index integer DEFAULT 0,
  created_by uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- Create chat_messages table
CREATE TABLE IF NOT EXISTS chat_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id uuid REFERENCES rooms(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE,
  message text NOT NULL,
  message_type text DEFAULT 'message' CHECK (message_type IN ('message', 'system')),
  created_at timestamptz DEFAULT now()
);

-- Create study_sessions table
CREATE TABLE IF NOT EXISTS study_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id uuid REFERENCES rooms(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  start_time timestamptz DEFAULT now(),
  end_time timestamptz,
  focus_time integer DEFAULT 0,
  completed_tasks integer DEFAULT 0,
  is_active boolean DEFAULT true
);

-- Create task_user_status table
CREATE TABLE IF NOT EXISTS task_user_status (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  task_id uuid REFERENCES tasks(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  user_name text NOT NULL,
  status text NOT NULL,
  updated_at timestamptz DEFAULT now(),
  UNIQUE(task_id, user_id)
);

-- Create task_activity_log table
CREATE TABLE IF NOT EXISTS task_activity_log (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  task_id uuid REFERENCES tasks(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  user_name text NOT NULL,
  action text NOT NULL,
  timestamp timestamptz DEFAULT now()
);

-- Create goals table
CREATE TABLE IF NOT EXISTS goals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  userid uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  title text NOT NULL,
  description text,
  target_value integer,
  current_value integer DEFAULT 0,
  iscompleted boolean DEFAULT false,
  createdat timestamptz DEFAULT now(),
  updatedat timestamptz DEFAULT now()
);

-- Enable Row Level Security
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE room_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE study_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE task_user_status ENABLE ROW LEVEL SECURITY;
ALTER TABLE task_activity_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE goals ENABLE ROW LEVEL SECURITY;

-- Drop existing policies to avoid conflicts
DROP POLICY IF EXISTS "Users can view all profiles" ON profiles;
DROP POLICY IF EXISTS "Users can update own profile" ON profiles;
DROP POLICY IF EXISTS "Users can insert own profile" ON profiles;

-- Profiles policies
CREATE POLICY "Users can view all profiles"
  ON profiles FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can update own profile"
  ON profiles FOR UPDATE
  TO authenticated
  USING (auth.uid() = id);

CREATE POLICY "Users can insert own profile"
  ON profiles FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = id);

-- Drop existing room policies
DROP POLICY IF EXISTS "rooms_select_final" ON rooms;
DROP POLICY IF EXISTS "Users can create rooms" ON rooms;
DROP POLICY IF EXISTS "Room admins can update rooms" ON rooms;
DROP POLICY IF EXISTS "Room admins can delete rooms" ON rooms;

-- Rooms policies
CREATE POLICY "Users can view accessible rooms"
  ON rooms FOR SELECT
  TO authenticated
  USING (
    NOT is_private 
    OR admin_id = auth.uid()
    OR id IN (
      SELECT room_id FROM room_members WHERE user_id = auth.uid()
    )
  );

CREATE POLICY "Users can create rooms"
  ON rooms FOR INSERT
  TO authenticated
  WITH CHECK (admin_id = auth.uid());

CREATE POLICY "Room admins can update rooms"
  ON rooms FOR UPDATE
  TO authenticated
  USING (admin_id = auth.uid());

CREATE POLICY "Room admins can delete rooms"
  ON rooms FOR DELETE
  TO authenticated
  USING (admin_id = auth.uid());

-- Drop existing room_members policies
DROP POLICY IF EXISTS "room_members_select_final" ON room_members;
DROP POLICY IF EXISTS "Users can join rooms" ON room_members;
DROP POLICY IF EXISTS "Users can update their membership status" ON room_members;
DROP POLICY IF EXISTS "room_members_delete_final" ON room_members;

-- Room members policies
CREATE POLICY "Users can view room members"
  ON room_members FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can join rooms"
  ON room_members FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users can update their membership status"
  ON room_members FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY "Users can leave rooms or admins can remove"
  ON room_members FOR DELETE
  TO authenticated
  USING (
    user_id = auth.uid()
    OR room_id IN (
      SELECT id FROM rooms WHERE admin_id = auth.uid()
    )
  );

-- Drop existing task policies
DROP POLICY IF EXISTS "tasks_select_final" ON tasks;
DROP POLICY IF EXISTS "tasks_insert_final" ON tasks;
DROP POLICY IF EXISTS "Task creators and assignees can update tasks" ON tasks;
DROP POLICY IF EXISTS "Task creators and room admins can delete tasks" ON tasks;

-- Tasks policies
CREATE POLICY "Users can view tasks"
  ON tasks FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can create tasks"
  ON tasks FOR INSERT
  TO authenticated
  WITH CHECK (created_by = auth.uid());

CREATE POLICY "Task creators and assignees can update tasks"
  ON tasks FOR UPDATE
  TO authenticated
  USING (created_by = auth.uid() OR assignee_id = auth.uid() OR EXISTS (
    SELECT 1 FROM rooms 
    WHERE rooms.id = room_id AND admin_id = auth.uid()
  ));

CREATE POLICY "Task creators and room admins can delete tasks"
  ON tasks FOR DELETE
  TO authenticated
  USING (created_by = auth.uid() OR EXISTS (
    SELECT 1 FROM rooms 
    WHERE rooms.id = room_id AND admin_id = auth.uid()
  ));

-- Drop existing chat policies
DROP POLICY IF EXISTS "chat_messages_select_final" ON chat_messages;
DROP POLICY IF EXISTS "chat_messages_insert_final" ON chat_messages;

-- Chat messages policies
CREATE POLICY "Users can view messages"
  ON chat_messages FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can send messages"
  ON chat_messages FOR INSERT
  TO authenticated
  WITH CHECK (
    user_id = auth.uid() 
    OR user_id IS NULL
  );

-- Study sessions policies
CREATE POLICY "Users can view their own sessions"
  ON study_sessions FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY "Users can create their own sessions"
  ON study_sessions FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users can update their own sessions"
  ON study_sessions FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid());

-- Task user status policies
CREATE POLICY "Users can view task user status"
  ON task_user_status FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can manage their own task status"
  ON task_user_status FOR ALL
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Task activity log policies
CREATE POLICY "Users can view task activity"
  ON task_activity_log FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can create task activity"
  ON task_activity_log FOR INSERT
  TO authenticated
  WITH CHECK (user_id = auth.uid());

-- Goals policies
CREATE POLICY "Users can manage their own goals"
  ON goals FOR ALL
  TO authenticated
  USING (userid = auth.uid())
  WITH CHECK (userid = auth.uid());

-- Functions
CREATE OR REPLACE FUNCTION generate_room_code()
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  code text;
  exists_check boolean;
  attempts integer := 0;
  max_attempts integer := 100;
BEGIN
  LOOP
    -- Generate 6 character code using random characters
    code := upper(substring(md5(random()::text) from 1 for 6));
    
    -- Check if code already exists
    SELECT EXISTS(SELECT 1 FROM rooms WHERE rooms.code = code) INTO exists_check;
    
    -- If code doesn't exist, return it
    IF NOT exists_check THEN
      RETURN code;
    END IF;
    
    -- Prevent infinite loop
    attempts := attempts + 1;
    IF attempts >= max_attempts THEN
      -- Fallback to timestamp-based code
      code := upper(substring(md5(extract(epoch from now())::text || random()::text) from 1 for 6));
      RETURN code;
    END IF;
  END LOOP;
END;
$$;

CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION update_user_rank()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  -- Update rank based on total points
  IF NEW.total_points >= 5000 THEN
    NEW.rank = 'Master';
  ELSIF NEW.total_points >= 1500 THEN
    NEW.rank = 'Expert';
  ELSIF NEW.total_points >= 500 THEN
    NEW.rank = 'Scholar';
  ELSIF NEW.total_points >= 100 THEN
    NEW.rank = 'Student';
  ELSE
    NEW.rank = 'Beginner';
  END IF;
  
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION get_user_study_stats(user_uuid uuid)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  result json;
BEGIN
  SELECT json_build_object(
    'total_focus_minutes', COALESCE(SUM(focus_time), 0),
    'total_sessions', COUNT(*),
    'completed_tasks', COALESCE(SUM(completed_tasks), 0),
    'active_sessions', COUNT(*) FILTER (WHERE is_active = true)
  )
  INTO result
  FROM study_sessions
  WHERE user_id = user_uuid;
  
  RETURN result;
END;
$$;

CREATE OR REPLACE FUNCTION get_room_total_study_time(room_uuid uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  total_minutes integer;
BEGIN
  SELECT COALESCE(SUM(focus_time), 0)
  INTO total_minutes
  FROM study_sessions
  WHERE room_id = room_uuid;
  
  RETURN total_minutes;
END;
$$;

CREATE OR REPLACE FUNCTION join_room_with_code(room_code text, user_uuid uuid)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  room_record RECORD;
  member_count integer;
  result json;
BEGIN
  -- Find the room by code
  SELECT * INTO room_record
  FROM rooms
  WHERE code = upper(room_code) AND is_active = true;
  
  -- Check if room exists
  IF NOT FOUND THEN
    RETURN json_build_object(
      'success', false,
      'message', 'Room not found or inactive'
    );
  END IF;
  
  -- Check if user is already a member
  IF EXISTS (
    SELECT 1 FROM room_members 
    WHERE room_id = room_record.id AND user_id = user_uuid
  ) THEN
    RETURN json_build_object(
      'success', true,
      'message', 'Already a member',
      'room_id', room_record.id
    );
  END IF;
  
  -- Check room capacity
  SELECT COUNT(*) INTO member_count
  FROM room_members
  WHERE room_id = room_record.id;
  
  IF member_count >= room_record.max_members THEN
    RETURN json_build_object(
      'success', false,
      'message', 'Room is full'
    );
  END IF;
  
  -- Add user to room
  INSERT INTO room_members (room_id, user_id, is_online)
  VALUES (room_record.id, user_uuid, true);
  
  RETURN json_build_object(
    'success', true,
    'message', 'Successfully joined room',
    'room_id', room_record.id
  );
END;
$$;

CREATE OR REPLACE FUNCTION get_room_details_for_join(room_code text)
RETURNS TABLE(
  id uuid,
  name text,
  description text,
  admin_id uuid,
  max_members integer,
  current_members bigint,
  is_private boolean
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    r.id,
    r.name,
    r.description,
    r.admin_id,
    r.max_members,
    COALESCE(COUNT(rm.user_id), 0) as current_members,
    r.is_private
  FROM rooms r
  LEFT JOIN room_members rm ON r.id = rm.room_id
  WHERE r.code = upper(room_code) AND r.is_active = true
  GROUP BY r.id, r.name, r.description, r.admin_id, r.max_members, r.is_private;
END;
$$;

CREATE OR REPLACE FUNCTION get_user_room_today_focus_time(user_uuid uuid, room_uuid uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  total_minutes integer;
  today_start timestamptz;
  today_end timestamptz;
BEGIN
  -- Get today's date range
  today_start := date_trunc('day', now());
  today_end := today_start + interval '1 day';
  
  SELECT COALESCE(SUM(focus_time), 0)
  INTO total_minutes
  FROM study_sessions
  WHERE user_id = user_uuid 
    AND room_id = room_uuid
    AND start_time >= today_start 
    AND start_time < today_end;
  
  RETURN total_minutes;
END;
$$;

CREATE OR REPLACE FUNCTION get_study_streak_data(p_user_id uuid, p_start_date timestamptz, p_end_date timestamptz)
RETURNS TABLE(
  study_date date,
  total_minutes integer
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    date_trunc('day', ss.start_time)::date as study_date,
    COALESCE(SUM(ss.focus_time), 0)::integer as total_minutes
  FROM study_sessions ss
  WHERE ss.user_id = p_user_id
    AND ss.start_time >= p_start_date
    AND ss.start_time <= p_end_date
    AND ss.focus_time > 0
  GROUP BY date_trunc('day', ss.start_time)
  ORDER BY study_date;
END;
$$;

-- Triggers
DROP TRIGGER IF EXISTS update_rooms_updated_at ON rooms;
DROP TRIGGER IF EXISTS update_tasks_updated_at ON tasks;
DROP TRIGGER IF EXISTS update_rank_trigger ON profiles;

CREATE TRIGGER update_rooms_updated_at
  BEFORE UPDATE ON rooms
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_tasks_updated_at
  BEFORE UPDATE ON tasks
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_rank_trigger
  BEFORE UPDATE ON profiles
  FOR EACH ROW
  WHEN (OLD.total_points IS DISTINCT FROM NEW.total_points)
  EXECUTE FUNCTION update_user_rank();

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_rooms_code ON rooms(code);
CREATE INDEX IF NOT EXISTS idx_rooms_admin_id ON rooms(admin_id);
CREATE INDEX IF NOT EXISTS idx_room_members_room_id ON room_members(room_id);
CREATE INDEX IF NOT EXISTS idx_room_members_user_id ON room_members(user_id);
CREATE INDEX IF NOT EXISTS idx_room_members_composite ON room_members(room_id, user_id);
CREATE INDEX IF NOT EXISTS idx_tasks_room_id ON tasks(room_id);
CREATE INDEX IF NOT EXISTS idx_tasks_assignee_id ON tasks(assignee_id);
CREATE INDEX IF NOT EXISTS idx_chat_messages_room_id ON chat_messages(room_id);
CREATE INDEX IF NOT EXISTS idx_study_sessions_room_id ON study_sessions(room_id);
CREATE INDEX IF NOT EXISTS idx_study_sessions_user_id ON study_sessions(user_id);
CREATE INDEX IF NOT EXISTS idx_task_user_status_task_id ON task_user_status(task_id);
CREATE INDEX IF NOT EXISTS idx_task_activity_log_task_id ON task_activity_log(task_id);
CREATE INDEX IF NOT EXISTS idx_goals_userid ON goals(userid);
-- A
dditional chat system tables from the latest migration
CREATE TABLE IF NOT EXISTS chat_presence (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id uuid REFERENCES rooms(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  status text DEFAULT 'online' CHECK (status IN ('online', 'offline', 'away')),
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now(),
  UNIQUE(room_id, user_id)
);

CREATE TABLE IF NOT EXISTS chat_typing_indicators (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id uuid REFERENCES rooms(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  is_typing boolean DEFAULT false,
  updated_at timestamptz DEFAULT now(),
  UNIQUE(room_id, user_id)
);

CREATE TABLE IF NOT EXISTS chat_reactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  message_id uuid REFERENCES chat_messages(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  emoji text NOT NULL,
  created_at timestamptz DEFAULT now(),
  UNIQUE(message_id, user_id, emoji)
);

-- Enable RLS on chat system tables
ALTER TABLE chat_presence ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_typing_indicators ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_reactions ENABLE ROW LEVEL SECURITY;

-- Chat presence policies
CREATE POLICY "Users can view presence"
  ON chat_presence FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can manage their own presence"
  ON chat_presence FOR ALL
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Chat typing indicators policies
CREATE POLICY "Users can view typing indicators"
  ON chat_typing_indicators FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can manage their own typing status"
  ON chat_typing_indicators FOR ALL
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Chat reactions policies
CREATE POLICY "Users can view reactions"
  ON chat_reactions FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Users can manage their own reactions"
  ON chat_reactions FOR ALL
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Indexes for chat system tables
CREATE INDEX IF NOT EXISTS idx_chat_presence_room_id ON chat_presence(room_id);
CREATE INDEX IF NOT EXISTS idx_chat_presence_user_id ON chat_presence(user_id);
CREATE INDEX IF NOT EXISTS idx_chat_typing_indicators_room_id ON chat_typing_indicators(room_id);
CREATE INDEX IF NOT EXISTS idx_chat_reactions_message_id ON chat_reactions(message_id);

-- Functions for chat system
CREATE OR REPLACE FUNCTION update_chat_presence_updated_at()
RETURNS trigger AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION update_chat_typing_updated_at()
RETURNS trigger AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Triggers for chat system
DROP TRIGGER IF EXISTS update_chat_presence_updated_at ON chat_presence;
DROP TRIGGER IF EXISTS update_chat_typing_updated_at ON chat_typing_indicators;

CREATE TRIGGER update_chat_presence_updated_at
  BEFORE UPDATE ON chat_presence
  FOR EACH ROW
  EXECUTE FUNCTION update_chat_presence_updated_at();

CREATE TRIGGER update_chat_typing_updated_at
  BEFORE UPDATE ON chat_typing_indicators
  FOR EACH ROW
  EXECUTE FUNCTION update_chat_typing_updated_at();