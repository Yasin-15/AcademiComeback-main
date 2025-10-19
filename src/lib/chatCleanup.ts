import { supabase } from './supabase'

/**
 * Clean up chat messages for rooms that have been inactive for more than 1 hour
 */
export const cleanupInactiveChats = async () => {
  try {
    console.log('🧹 Starting chat cleanup for inactive rooms...')
    
    // Get rooms that have been inactive for more than 1 hour
    const oneHourAgo = new Date(Date.now() - 60 * 60 * 1000).toISOString()
    
    // Find inactive rooms based on room_members last_seen
    const { data: inactiveRooms, error: roomsError } = await supabase
      .from('room_members')
      .select('room_id')
      .lt('last_seen', oneHourAgo)
      .eq('is_online', false)

    if (roomsError) {
      console.error('Error finding inactive rooms:', roomsError)
      return
    }

    if (!inactiveRooms || inactiveRooms.length === 0) {
      console.log('✅ No inactive rooms found')
      return
    }

    const inactiveRoomIds = [...new Set(inactiveRooms.map(room => room.room_id))]
    console.log(`🗑️ Found ${inactiveRoomIds.length} inactive rooms to cleanup`)

    // Delete old chat messages for inactive rooms (keep messages from last 24 hours)
    const twentyFourHoursAgo = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString()
    
    const { error: messagesError } = await supabase
      .from('chat_messages')
      .delete()
      .in('room_id', inactiveRoomIds)
      .lt('created_at', twentyFourHoursAgo)

    if (messagesError) {
      console.error('Error deleting chat messages:', messagesError)
      return
    }

    console.log(`✅ Successfully cleaned up old messages from ${inactiveRoomIds.length} inactive rooms`)
    
  } catch (error) {
    console.error('Error during chat cleanup:', error)
  }
}

/**
 * Schedule periodic cleanup (run every hour)
 */
let cleanupInterval: NodeJS.Timeout | null = null

export const scheduleChatCleanup = () => {
  // Clear existing interval to prevent duplicates
  if (cleanupInterval) {
    clearInterval(cleanupInterval)
  }
  // Run cleanup every hour
  cleanupInterval = setInterval(cleanupInactiveChats, 60 * 60 * 1000)
  // Also run cleanup immediately
  cleanupInactiveChats()
  console.log('⏰ Chat cleanup scheduled to run every hour')
}

// Add cleanup function to clear interval
export const stopChatCleanup = () => {
  if (cleanupInterval) {
    clearInterval(cleanupInterval)
    cleanupInterval = null
    console.log('🛑 Chat cleanup stopped')
  }
}

/**
 * Manual cleanup trigger
 */
export const triggerChatCleanup = () => {
  console.log('🔧 Manual chat cleanup triggered')
  cleanupInactiveChats()
} 