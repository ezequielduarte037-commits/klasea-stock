CREATE OR REPLACE FUNCTION public.compras_email_tomar(p_id uuid)
 RETURNS SETOF compras_emails
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  update public.compras_emails
     set estado    = 'enviando',
         intentos  = intentos + 1,
         tomado_at = now()
   where id = p_id
     and (
       estado = 'pendiente'
       or (estado = 'error' and intentos < 3)
       or (estado = 'enviando' and tomado_at < now() - interval '5 minutes')
     )
  returning *;
$function$;
