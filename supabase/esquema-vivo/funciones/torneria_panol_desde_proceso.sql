CREATE OR REPLACE FUNCTION public.torneria_panol_desde_proceso()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.torneria_reconciliar_panol(new.obra_id);
  return null;
end;
$function$;
