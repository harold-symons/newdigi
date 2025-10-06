import { supabase } from './lib/supabase'

   async function testConnection() {
     const { data, error } = await supabase.auth.getSession()
     
     if (error) {
       console.log('Error:', error)
     } else {
       console.log('Successfully connected to Supabase!')
       console.log('Session data:', data)
     }
   }

   testConnection()