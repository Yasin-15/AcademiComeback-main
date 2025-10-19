// Script to apply chat system fixes to remote Supabase database
import { createClient } from '@supabase/supabase-js'
import fs from 'fs'

// Read environment variables
const supabaseUrl = process.env.VITE_SUPABASE_URL
const supabaseServiceKey = process.env.SUPABASE_SERVICE_ROLE_KEY || process.env.VITE_SUPABASE_ANON_KEY

if (!supabaseUrl || !supabaseServiceKey) {
    console.error('Missing Supabase credentials. Please check your .env file.')
    process.exit(1)
}

const supabase = createClient(supabaseUrl, supabaseServiceKey)

async function applyChatFixes() {
    console.log('🔧 Applying chat system fixes...')

    try {
        // Read the migration file
        const migrationSQL = fs.readFileSync('supabase/migrations/20250119000003_fix_chat_constraints.sql', 'utf8')

        // Execute the migration
        const { data, error } = await supabase.rpc('exec_sql', { sql: migrationSQL })

        if (error) {
            console.error('❌ Error applying migration:', error)
            return
        }

        console.log('✅ Chat system fixes applied successfully!')
        console.log('🔍 Verifying table structure...')

        // Verify the fixes
        const { data: columns, error: columnsError } = await supabase
            .from('information_schema.columns')
            .select('table_name, column_name, data_type, is_nullable')
            .in('table_name', ['chat_messages', 'chat_typing_indicators'])
            .eq('table_schema', 'public')
            .order('table_name, ordinal_position')

        if (columnsError) {
            console.error('❌ Error verifying tables:', columnsError)
            return
        }

        console.log('📋 Table structure:')
        console.table(columns)

    } catch (error) {
        console.error('❌ Unexpected error:', error)
    }
}

applyChatFixes()