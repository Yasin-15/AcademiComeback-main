-- Verify all tables were created successfully
SELECT 
  schemaname,
  tablename,
  tableowner
FROM pg_tables 
WHERE schemaname = 'public' 
  AND tablename IN (
    'profiles',
    'rooms', 
    'room_members',
    'tasks',
    'chat_messages',
    'study_sessions',
    'task_user_status',
    'task_activity_log',
    'goals',
    'chat_presence',
    'chat_typing_indicators',
    'chat_reactions'
  )
ORDER BY tablename;