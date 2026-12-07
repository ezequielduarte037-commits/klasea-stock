CREATE OR REPLACE FUNCTION public.panol_recalc_estado(p_envio uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  n int;
  rec int;
  touched int;
  cur text;
begin
  select estado into cur from public.panol_envios where id = p_envio;
  if cur is null or cur in ('cerrado','cancelado','borrador') then
    return;
  end if;

  select count(*),
         count(*) filter (where estado = 'recibido'),
         count(*) filter (where estado <> 'pendiente')
    into n, rec, touched
  from public.panol_envio_items
  where envio_id = p_envio;

  if n = 0 then
    return;
  end if;

  update public.panol_envios
     set estado = case
                    when rec = n then 'recibido'
                    when touched > 0 then 'parcial'
                    else 'enviado'
                  end,
         recibido_at = case when rec = n then coalesce(recibido_at, now()) else recibido_at end,
         updated_at = now()
   where id = p_envio;
end;
$function$;
