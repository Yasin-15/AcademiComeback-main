# Chat System Fix Instructions

You're getting 400 Bad Request errors because:

1. **chat_messages table**: The code sends `message_type: 'text'` but the database constraint only allows `'message'` or `'system'`
2. **chat_typing_indicators table**: Missing columns and constraints for proper upsert operations

## Quick Fix Steps

### Step 1: Apply Database Changes

Go to your Supabase dashboard → SQL Editor and run this SQL:

```sql
-- Fix chat_messages table
ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS content text;
ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS reply_to uuid REFERENCES chat_messages(id);
ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS metadata jsonb;

-- Update message_type constraint to allow 'text'
ALTER TABLE chat_messages DROP CONSTRAINT IF EXISTS chat_messages_message_type_check;
ALTER TABLE chat_messages ADD CONSTRAINT chat_messages_message_type_check 
  CHECK (message_type IN ('message', 'system', 'text'));

-- Copy existing message content to content column
UPDATE chat_messages SET content = message WHERE content IS NULL AND message IS NOT NULL;

-- Fix chat_typing_indicators table
ALTER TABLE chat_typing_indicators ADD COLUMN IF NOT EXISTS is_typing boolean DEFAULT false;
ALTER TABLE chat_typing_indicators ADD COLUMN IF NOT EXISTS updated_at timestamptz DEFAULT now();
ALTER TABLE chat_typing_indicators ADD COLUMN IF NOT EXISTS started_at timestamptz;

-- Ensure proper unique constraint for upserts
ALTER TABLE chat_typing_indicators DROP CONSTRAINT IF EXISTS chat_typing_indicators_room_id_user_id_key;
ALTER TABLE chat_typing_indicators ADD CONSTRAINT chat_typing_indicators_room_id_user_id_key 
  UNIQUE(room_id, user_id);

-- Create indexes
CREATE INDEX IF NOT EXISTS idx_chat_messages_reply_to ON chat_messages(reply_to);
CREATE INDEX IF NOT EXISTS idx_chat_messages_metadata ON chat_messages USING gin(metadata);
```

### Step 2: Code Changes Applied

I've already fixed the WebSocket code to:
- Use `message_type: 'message'` instead of `'text'`
- Remove the `started_at` field that was causing issues
- Add backward compatibility by including both `content` and `message` fields

## What Was Fixed

1. **Message Type Constraint**: Updated to allow 'text', 'message', and 'system' values
2. **Missing Columns**: Added `content`, `reply_to`, `metadata` to chat_messages
3. **Typing Indicators**: Added missing columns and proper unique constraints
4. **WebSocket Code**: Fixed message_type values and removed problematic fields

After applying the SQL changes, your chat system should work without the 400 errors!