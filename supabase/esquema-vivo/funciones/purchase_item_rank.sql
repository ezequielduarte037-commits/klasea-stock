CREATE OR REPLACE FUNCTION public.purchase_item_rank(p_status text)
 RETURNS integer
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select case p_status
    when 'pendiente' then 0
    when 'pedido'    then 1
    when 'parcial'   then 2
    when 'en_panol'  then 2
    when 'recibido'  then 3
    else null
  end;
$function$;
