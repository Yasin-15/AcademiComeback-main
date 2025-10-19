/*
  # Add missing chat system tables

  1. New Tables
    - `chat_presence` - Track user presence in chat rooms
    - `chat_typing_indicators` - Track typing status
    - `chat_reactions` - Message reactions

  2. Security
    - Enable RLS on all new tables
    - Add appropriate policies for authenticated users
*/

-- Create chat_presence table
CREATE TABLE IF NOT EXISTS chat_presence (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id uuid REFERENCES rooms(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  status text DEFAULT 'online' CHECK (status IN ('online', 'offline', 'away')),
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now(),
  UNIQUE(room_id, user_id)
);

-- Create chat_typing_indicators table
CREATE TABLE IF NOT EXISTS chat_typing_indicators (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id uuid REFERENCES rooms(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  is_typing boolean DEFAULT false,
  updated_at timestamptz DEFAULT now(),
  UNIQUE(room_id, user_id)
);

-- Create chat_reactions table
CREATE TABLE IF NOT EXISTS chat_reactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  message_id uuid REFERENCES chat_messages(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  emoji text NOT NULL,
  created_at timestamptz DEFAULT now(),
  UNIQUE(message_id, user_id, emoji)
);

-- Enable Row Level Security
ALTER TABLE chat_presence ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_typing_indicators ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_reactions ENABLE ROW LEVEL SECURITY;

-- Chat presence policies
CREATE POLICY "Room members can view presence"
  ON chat_presence FOR SELECT
  TO authenticated
  USING (EXISTS (
    SELECT 1 FROM room_members 
    WHERE room_id = chat_presence.room_id AND user_id = auth.uid()
  ));

CREATE POLICY "Users can manage their own presence"
  ON chat_presence FOR ALL
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Chat typing indicators policies
CREATE POLICY "Room members can view typing indicators"
  ON chat_typing_indicators FOR SELECT
  TO authenticated
  USING (EXISTS (
    SELECT 1 FROM room_members 
    WHERE room_id = chat_typing_indicators.room_id AND user_id = auth.uid()
  ));

CREATE POLICY "Users can manage their own typing status"
  ON chat_typing_indicators FOR ALL
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Chat reactions policies
CREATE POLICY "Room members can view reactions"
  ON chat_reactions FOR SELECT
  TO authenticated
  USING (EXISTS (
    SELECT 1 FROM chat_messages cm
    JOIN room_members rm ON cm.room_id = rm.room_id
    WHERE cm.id = chat_reactions.message_id AND rm.user_id = auth.uid()
  ));

CREATE POLICY "Users can manage their own reactions"
  ON chat_reactions FOR ALL
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_chat_presence_room_id ON chat_presence(room_id);
CREATE INDEX IF NOT EXISTS idx_chat_presence_user_id ON chat_presence(user_id);
CREATE INDEX IF NOT EXISTS idx_chat_typing_indicators_room_id ON chat_typing_indicators(room_id);
CREATE INDEX IF NOT EXISTS idx_chat_reactions_message_id ON chat_reactions(message_id);

-- Function to update chat_presence updated_at
CREATE OR REPLACE FUNCTION update_chat_presence_updated_at()
RETURNS trigger AS $
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$ LANGUAGE plpgsql;

-- Function to update chat_typing_indicators updated_at
CREATE OR REPLACE FUNCTION update_chat_typing_updated_at()
RETURNS trigger AS $
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$ LANGUAGE plpgsql;

-- Triggers for updated_at
CREATE TRIGGER update_chat_presence_updated_at
  BEFORE UPDATE ON chat_presence
  FOR EACH ROW
  EXECUTE FUNCTION update_chat_presence_updated_at();

CREATE TRIGGER update_chat_typing_updated_at
  BEFORE UPDATE ON chat_typing_indicators
  FOR EACH ROW
  EXECUTE FUNCTION update_chat_typing_updated_at();