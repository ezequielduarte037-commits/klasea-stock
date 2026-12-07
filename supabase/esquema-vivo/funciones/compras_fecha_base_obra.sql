CREATE OR REPLACE FUNCTION public.compras_fecha_base_obra(p_obra_id uuid, p_referencia text DEFAULT 'desmolde'::text)
 RETURNS date
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select case
    when p_referencia = 'botada' then coalesce(o.botada_real, o.botada)
    else coalesce(o.desmolde_real, o.desmolde_estimado)
  end
  from public.produccion_obras o
  where o.id = p_obra_id;
$function$;
