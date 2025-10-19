-- Fix missing columns in tasks, chat_messages, and chat_presence tables
-- This addresses the PGRST204 and 42703 errors about missing columns

-- Add missing priority column to tasks table
ALTER TABLE tasks ADD COLUMN IF NOT EXISTS priority text DEFAULT 'medium' CHECK (priority IN ('low', 'medium', 'high', 'urgent'));

-- Add missing columns to chat_messages table
ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS content text;
ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS reply_to uuid REFERENCES chat_messages(id);

-- Add missing last_seen column to chat_presence table
ALTER TABLE chat_presence ADD COLUMN IF NOT EXISTS last_seen timestamp with time zone DEFAULT now();

-- Update existing records to copy message to content
UPDATE chat_messages SET content = message WHERE content IS NULL;

-- Make content column NOT NULL after updating existing records
ALTER TABLE chat_messages ALTER COLUMN content SET NOT NULL;

-- Create indexes for new columns
CREATE INDEX IF NOT EXISTS idx_tasks_priority ON tasks(priority);
CREATE INDEX IF NOT EXISTS idx_chat_messages_reply_to ON chat_messages(reply_to);
CREATE INDEX IF NOT EXISTS idx_chat_presence_last_seen ON chat_presence(last_seen);

-- Update the chat_messages table to use content as the primary message field
-- but keep message column for backward compatibility
CREATE OR REPLACE FUNCTION sync_chat_message_content()
RETURNS trigger AS $$
BEGIN
  -- If content is provided but message is not, copy content to message
  IF NEW.content IS NOT NULL AND (NEW.message IS NULL OR NEW.message = '') THEN
    NEW.message = NEW.content;
  END IF;
  
  -- If message is provided but content is not, copy message to content
  IF NEW.message IS NOT NULL AND (NEW.content IS NULL OR NEW.content = '') THEN
    NEW.content = NEW.message;
  END IF;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger to keep message and content in sync
DROP TRIGGER IF EXISTS sync_chat_message_content_trigger ON chat_messages;
CREATE TRIGGER sync_chat_message_content_trigger
  BEFORE INSERT OR UPDATE ON chat_messages
  FOR EACH ROW
  EXECUTE FUNCTION sync_chat_message_content();