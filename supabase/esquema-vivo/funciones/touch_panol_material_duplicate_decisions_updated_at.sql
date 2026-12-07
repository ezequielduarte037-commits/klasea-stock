CREATE OR REPLACE FUNCTION public.touch_panol_material_duplicate_decisions_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  new.updated_at = now();
  return new;
end;
$function$;
