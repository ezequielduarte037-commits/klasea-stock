CREATE OR REPLACE FUNCTION public.panol_snapshot_ocupado_en_otra_sede(p_snapshot_id uuid, p_sede text, p_envio_item_id uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1
      from public.panol_obra_materiales_snapshot s
     where s.id = p_snapshot_id
       and s.stock_sede is not null
       and s.stock_sede <> p_sede
       and s.recepcion_estado in ('recibido', 'parcial')
       and s.panol_envio_item_id is distinct from p_envio_item_id
  );
$function$;
