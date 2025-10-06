import { supabase } from './supabase.js'

// ============================================================================
// CIRCLES
// ============================================================================

/**
 * Create a new circle
 * @param {string} name - Circle name
 * @param {string} description - Optional circle description
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function createCircle(name, description = null) {
  try {
    const { data: { user } } = await supabase.auth.getUser()
    
    if (!user) {
      return { data: null, error: new Error('User not authenticated') }
    }

    const { data, error } = await supabase
      .from('circles')
      .insert([
        {
          owner_id: user.id,
          name,
          description
        }
      ])
      .select()
      .single()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Get all circles for the current user (owned + member of)
 * @returns {Promise<{data: Array|null, error: Error|null}>}
 */
export async function getUserCircles() {
  try {
    const { data: { user } } = await supabase.auth.getUser()
    
    if (!user) {
      return { data: null, error: new Error('User not authenticated') }
    }

    // Get circles user owns or is a member of
    const { data, error } = await supabase
      .from('circles')
      .select(`
        id,
        owner_id,
        name,
        description,
        created_at,
        updated_at,
        circle_memberships(count)
      `)
      .or(`owner_id.eq.${user.id},circle_memberships.user_id.eq.${user.id}`)
      .order('created_at', { ascending: false })

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Get a specific circle with its members
 * @param {string} circleId - Circle UUID
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function getCircleWithMembers(circleId) {
  try {
    const { data, error } = await supabase
      .from('circles')
      .select(`
        *,
        circle_memberships(
          user_id,
          joined_at,
          role,
          users(id, name, email)
        )
      `)
      .eq('id', circleId)
      .single()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Update a circle
 * @param {string} circleId - Circle UUID
 * @param {Object} updates - Fields to update (name, description)
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function updateCircle(circleId, updates) {
  try {
    const { data, error } = await supabase
      .from('circles')
      .update(updates)
      .eq('id', circleId)
      .select()
      .single()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Delete a circle (owner only)
 * @param {string} circleId - Circle UUID
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function deleteCircle(circleId) {
  try {
    const { data, error } = await supabase
      .from('circles')
      .delete()
      .eq('id', circleId)
      .select()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

// ============================================================================
// CIRCLE MEMBERSHIPS
// ============================================================================

/**
 * Add members to a circle
 * @param {string} circleId - Circle UUID
 * @param {Array<string>} userIds - Array of user UUIDs to add
 * @param {string} role - Member role (default: 'member')
 * @returns {Promise<{data: Array|null, error: Error|null}>}
 */
export async function addMembersToCircle(circleId, userIds, role = 'member') {
  try {
    const memberships = userIds.map(userId => ({
      circle_id: circleId,
      user_id: userId,
      role
    }))

    const { data, error } = await supabase
      .from('circle_memberships')
      .insert(memberships)
      .select()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Remove a member from a circle
 * @param {string} circleId - Circle UUID
 * @param {string} userId - User UUID to remove
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function removeMemberFromCircle(circleId, userId) {
  try {
    const { data, error } = await supabase
      .from('circle_memberships')
      .delete()
      .eq('circle_id', circleId)
      .eq('user_id', userId)
      .select()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Leave a circle (user removes themselves)
 * @param {string} circleId - Circle UUID
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function leaveCircle(circleId) {
  try {
    const { data: { user } } = await supabase.auth.getUser()
    
    if (!user) {
      return { data: null, error: new Error('User not authenticated') }
    }

    const { data, error } = await supabase
      .from('circle_memberships')
      .delete()
      .eq('circle_id', circleId)
      .eq('user_id', user.id)
      .select()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Get members of a circle
 * @param {string} circleId - Circle UUID
 * @returns {Promise<{data: Array|null, error: Error|null}>}
 */
export async function getCircleMembers(circleId) {
  try {
    const { data, error } = await supabase
      .from('circle_memberships')
      .select(`
        joined_at,
        role,
        users(id, name, email, created_at)
      `)
      .eq('circle_id', circleId)
      .order('joined_at', { ascending: false })

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

// ============================================================================
// POSTS
// ============================================================================

/**
 * Create a new post
 * @param {string} mediaUrl - URL to the media file
 * @param {string} caption - Optional post caption
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function createPost(mediaUrl, caption = null) {
  try {
    const { data: { user } } = await supabase.auth.getUser()
    
    if (!user) {
      return { data: null, error: new Error('User not authenticated') }
    }

    const { data, error } = await supabase
      .from('posts')
      .insert([
        {
          owner_id: user.id,
          media_url: mediaUrl,
          caption
        }
      ])
      .select()
      .single()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Update a post
 * @param {string} postId - Post UUID
 * @param {Object} updates - Fields to update (media_url, caption)
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function updatePost(postId, updates) {
  try {
    const { data, error } = await supabase
      .from('posts')
      .update(updates)
      .eq('id', postId)
      .select()
      .single()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Delete a post
 * @param {string} postId - Post UUID
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function deletePost(postId) {
  try {
    const { data, error } = await supabase
      .from('posts')
      .delete()
      .eq('id', postId)
      .select()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Get user's own posts
 * @param {number} limit - Number of posts to fetch
 * @param {number} offset - Offset for pagination
 * @returns {Promise<{data: Array|null, error: Error|null}>}
 */
export async function getUserPosts(limit = 20, offset = 0) {
  try {
    const { data: { user } } = await supabase.auth.getUser()
    
    if (!user) {
      return { data: null, error: new Error('User not authenticated') }
    }

    const { data, error } = await supabase
      .from('posts')
      .select(`
        *,
        circle_posts(
          circle_id,
          shared_at,
          circles(id, name)
        )
      `)
      .eq('owner_id', user.id)
      .order('created_at', { ascending: false })
      .range(offset, offset + limit - 1)

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

// ============================================================================
// CIRCLE POSTS
// ============================================================================

/**
 * Share a post to multiple circles
 * @param {string} postId - Post UUID
 * @param {Array<string>} circleIds - Array of circle UUIDs
 * @returns {Promise<{data: Array|null, error: Error|null}>}
 */
export async function sharePostToCircles(postId, circleIds) {
  try {
    const shares = circleIds.map(circleId => ({
      post_id: postId,
      circle_id: circleId
    }))

    const { data, error } = await supabase
      .from('circle_posts')
      .insert(shares)
      .select()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Remove a post from a circle
 * @param {string} postId - Post UUID
 * @param {string} circleId - Circle UUID
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function removePostFromCircle(postId, circleId) {
  try {
    const { data, error } = await supabase
      .from('circle_posts')
      .delete()
      .eq('post_id', postId)
      .eq('circle_id', circleId)
      .select()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Get all posts shared to a specific circle
 * @param {string} circleId - Circle UUID
 * @param {number} limit - Number of posts to fetch
 * @param {number} offset - Offset for pagination
 * @returns {Promise<{data: Array|null, error: Error|null}>}
 */
export async function getCirclePosts(circleId, limit = 20, offset = 0) {
  try {
    const { data, error } = await supabase
      .from('circle_posts')
      .select(`
        shared_at,
        posts(
          *,
          users(id, name)
        )
      `)
      .eq('circle_id', circleId)
      .order('shared_at', { ascending: false })
      .range(offset, offset + limit - 1)

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Get user's feed - all posts from circles they're members of
 * @param {number} limit - Number of posts to fetch
 * @param {number} offset - Offset for pagination
 * @returns {Promise<{data: Array|null, error: Error|null}>}
 */
export async function getUserFeed(limit = 20, offset = 0) {
  try {
    const { data: { user } } = await supabase.auth.getUser()
    
    if (!user) {
      return { data: null, error: new Error('User not authenticated') }
    }

    // Get all circles the user is a member of or owns
    const { data: userCircles, error: circlesError } = await supabase
      .from('circles')
      .select('id')
      .or(`owner_id.eq.${user.id},circle_memberships.user_id.eq.${user.id}`)

    if (circlesError) {
      return { data: null, error: circlesError }
    }

    const circleIds = userCircles.map(c => c.id)

    if (circleIds.length === 0) {
      return { data: [], error: null }
    }

    // Get posts shared to those circles
    const { data, error } = await supabase
      .from('circle_posts')
      .select(`
        shared_at,
        circles(id, name),
        posts(
          id,
          owner_id,
          media_url,
          caption,
          created_at,
          users(id, name)
        )
      `)
      .in('circle_id', circleIds)
      .order('shared_at', { ascending: false })
      .range(offset, offset + limit - 1)

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

// ============================================================================
// USERS
// ============================================================================

/**
 * Get user profile by ID
 * @param {string} userId - User UUID
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function getUserProfile(userId) {
  try {
    const { data, error } = await supabase
      .from('users')
      .select('*')
      .eq('id', userId)
      .single()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Update current user's profile
 * @param {Object} updates - Fields to update (name, email, etc.)
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function updateUserProfile(updates) {
  try {
    const { data: { user } } = await supabase.auth.getUser()
    
    if (!user) {
      return { data: null, error: new Error('User not authenticated') }
    }

    const { data, error } = await supabase
      .from('users')
      .update(updates)
      .eq('id', user.id)
      .select()
      .single()

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Search for users by name
 * @param {string} searchTerm - Search term
 * @param {number} limit - Number of results to return
 * @returns {Promise<{data: Array|null, error: Error|null}>}
 */
export async function searchUsers(searchTerm, limit = 10) {
  try {
    const { data, error } = await supabase
      .from('users')
      .select('id, name, email, created_at')
      .ilike('name', `%${searchTerm}%`)
      .limit(limit)

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

// ============================================================================
// STORAGE (for media uploads)
// ============================================================================

/**
 * Upload a file to Supabase Storage
 * @param {File} file - File object to upload
 * @param {string} bucket - Storage bucket name (default: 'post-media')
 * @param {string} folder - Optional folder path
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function uploadMedia(file, bucket = 'post-media', folder = '') {
  try {
    const { data: { user } } = await supabase.auth.getUser()
    
    if (!user) {
      return { data: null, error: new Error('User not authenticated') }
    }

    const fileExt = file.name.split('.').pop()
    const fileName = `${folder}${user.id}/${Date.now()}.${fileExt}`

    const { data, error } = await supabase.storage
      .from(bucket)
      .upload(fileName, file, {
        cacheControl: '3600',
        upsert: false
      })

    if (error) {
      return { data: null, error }
    }

    // Get public URL
    const { data: { publicUrl } } = supabase.storage
      .from(bucket)
      .getPublicUrl(fileName)

    return { data: { ...data, publicUrl }, error: null }
  } catch (error) {
    return { data: null, error }
  }
}

/**
 * Delete a file from Supabase Storage
 * @param {string} filePath - Path to the file in storage
 * @param {string} bucket - Storage bucket name (default: 'post-media')
 * @returns {Promise<{data: Object|null, error: Error|null}>}
 */
export async function deleteMedia(filePath, bucket = 'post-media') {
  try {
    const { data, error } = await supabase.storage
      .from(bucket)
      .remove([filePath])

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

