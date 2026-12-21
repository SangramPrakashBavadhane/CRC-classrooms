import { createClient } from 'npm:@supabase/supabase-js@2';

interface NotificationRecord {
  id?: string;
  person_id?: string;
  title?: string;
  body?: string;
}

interface WebhookPayload {
  type?: string;
  table?: string;
  record?: NotificationRecord;
}

Deno.serve(async (req: Request) => {
  try {
    const payload = (await req.json()) as WebhookPayload;
    const record = payload?.record;

    if (!record?.person_id || !record?.title || !record?.body) {
      console.error('Bad webhook payload:', JSON.stringify(payload));
      return new Response(
        JSON.stringify({ error: 'Missing person_id, title, or body in record.' }),
        { status: 400, headers: { 'Content-Type': 'application/json' } },
      );
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
    const gasUrl = Deno.env.get('GAS_WEB_APP_URL') ?? '';
    const mailSecret = Deno.env.get('MAIL_SECRET') ?? '';

    if (!gasUrl || !mailSecret) {
      console.error('Missing secrets:', {
        hasSupabaseUrl: Boolean(supabaseUrl),
        hasServiceRoleKey: Boolean(serviceRoleKey),
        hasGasWebAppUrl: Boolean(gasUrl),
        hasMailSecret: Boolean(mailSecret),
      });
      return new Response(
        JSON.stringify({ error: 'Missing GAS_WEB_APP_URL or MAIL_SECRET secret.' }),
        { status: 500, headers: { 'Content-Type': 'application/json' } },
      );
    }

    // 1. Look up recipient email & name from `public.persons`
    const supabase = createClient(supabaseUrl, serviceRoleKey);
    const { data: person, error: personError } = await supabase
      .from('persons')
      .select('email, full_name')
      .eq('id', record.person_id)
      .single();

    if (personError || !person?.email) {
      console.error('Recipient lookup failed:', record.person_id, personError);
      return new Response(
        JSON.stringify({ error: 'Recipient email not found.', details: personError }),
        { status: 404, headers: { 'Content-Type': 'application/json' } },
      );
    }

    // 2. Call Google Apps Script Web App to send via your Gmail
    const gasRes = await fetch(gasUrl, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        secret: mailSecret,
        to: person.email,
        subject: record.title,
        body: `${record.body}\n\n— CRC Smart Classroom, VNIT Nagpur`,
      }),
    });

    const gasText = await gasRes.text();
    if (!gasRes.ok) {
      console.error('Apps Script failed:', gasRes.status, gasText);
      return new Response(
        JSON.stringify({ error: 'Apps Script failed.', status: gasRes.status, body: gasText }),
        { status: 502, headers: { 'Content-Type': 'application/json' } },
      );
    }

    console.log('Email sent via Gmail Apps Script to:', person.email, gasText);
    return new Response(
      JSON.stringify({ ok: true, sentTo: person.email, result: gasText }),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  } catch (err) {
    console.error('Unhandled error in send-email:', err);
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: { 'Content-Type': 'application/json' } },
    );
  }
});
