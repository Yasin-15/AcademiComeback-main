-- Create missing chat system tables
-- This fixes the "Could not find the table 'public.chat_presence'" error

-- Drop existing policies if they exist to avoid conflicts
DROP POLICY IF EXISTS "Users can view presence in their rooms" ON chat_presence;
DROP POLICY IF EXISTS "Users can manage their own presence" ON chat_presence;
DROP POLICY IF EXISTS "Users can view typing in their rooms" ON chat_typing_indicators;
DROP POLICY IF EXISTS "Users can manage their own typing status" ON chat_typing_indicators;
DROP POLICY IF EXISTS "Users can view reactions in their rooms" ON chat_reactions;
DROP POLICY IF EXISTS "Users can manage their own reactions" ON chat_reactions;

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
CREATE POLICY "Users can view presence in their rooms"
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
CREATE POLICY "Users can view typing in their rooms"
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
CREATE POLICY "Users can view reactions in their rooms"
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

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_chat_presence_room_id ON chat_presence(room_id);
CREATE INDEX IF NOT EXISTS idx_chat_presence_user_id ON chat_presence(user_id);
CREATE INDEX IF NOT EXISTS idx_chat_typing_indicators_room_id ON chat_typing_indicators(room_id);
CREATE INDEX IF NOT EXISTS idx_chat_reactions_message_id ON chat_reactions(message_id);

-- Functions for updating timestamps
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

-- Drop existing triggers if they exist
DROP TRIGGER IF EXISTS update_chat_presence_updated_at ON chat_presence;
DROP TRIGGER IF EXISTS update_chat_typing_updated_at ON chat_typing_indicators;

-- Triggers for automatic timestamp updates
CREATE TRIGGER update_chat_presence_updated_at
  BEFORE UPDATE ON chat_presence
  FOR EACH ROW
  EXECUTE FUNCTION update_chat_presence_updated_at();

CREATE TRIGGER update_chat_typing_updated_at
  BEFORE UPDATE ON chat_typing_indicators
  FOR EACH ROW
  EXECUTE FUNCTION update_chat_typing_updated_at();