-- Fix missing columns causing chat system errors
-- Run this script in your Supabase SQL Editor

-- Add missing reply_to column to chat_messages table
ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS reply_to uuid REFERENCES chat_messages(id);

-- Add missing last_seen column to chat_presence table  
ALTER TABLE chat_presence ADD COLUMN IF NOT EXISTS last_seen timestamp with time zone DEFAULT now();

-- Add missing content column to chat_messages table (if not already exists)
ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS content text;

-- Update existing records to copy message to content where content is null
UPDATE chat_messages SET content = message WHERE content IS NULL AND message IS NOT NULL;

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_chat_messages_reply_to ON chat_messages(reply_to);
CREATE INDEX IF NOT EXISTS idx_chat_presence_last_seen ON chat_presence(last_seen);

-- Update chat_presence records to have last_seen values
UPDATE chat_presence SET last_seen = COALESCE(last_seen, now()) WHERE last_seen IS NULL;

-- Make sure the columns are properly set up
ALTER TABLE chat_presence ALTER COLUMN last_seen SET DEFAULT now();