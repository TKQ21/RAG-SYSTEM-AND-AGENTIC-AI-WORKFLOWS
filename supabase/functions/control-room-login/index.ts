import { corsHeaders } from 'npm:@supabase/supabase-js@2/cors'
import { createClient } from 'npm:@supabase/supabase-js@2'

const json = (b: unknown, status = 200) =>
  new Response(JSON.stringify(b), { status, headers: { ...corsHeaders, 'Content-Type': 'application/json' } })

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  try {
    const body = await req.json().catch(() => ({}))
    const password = typeof body?.password === 'string' ? body.password.trim() : ''
    if (!password || password.length > 200) return json({ error: 'Password required' }, 400)

    const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!)
    const { data: ok, error } = await admin.rpc('control_room_check_service', { _password: password })
    if (error) return json({ error: 'Verification failed' }, 500)
    if (ok !== true) return json({ error: 'Wrong password' }, 401)

    // Find the platform owner (super_admin) account
    const { data: roleRow } = await admin.from('user_roles').select('user_id').eq('role', 'super_admin').limit(1).maybeSingle()
    if (!roleRow?.user_id) return json({ error: 'No owner account configured' }, 500)
    const { data: u } = await admin.auth.admin.getUserById(roleRow.user_id)
    const email = u?.user?.email
    if (!email) return json({ error: 'Owner account missing email' }, 500)

    const { data: link, error: linkErr } = await admin.auth.admin.generateLink({ type: 'magiclink', email })
    if (linkErr || !link?.properties?.hashed_token) return json({ error: 'Could not start session' }, 500)
    return json({ token_hash: link.properties.hashed_token })
  } catch (_e) {
    return json({ error: 'Unexpected error' }, 500)
  }
})
