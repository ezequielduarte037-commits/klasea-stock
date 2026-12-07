CREATE OR REPLACE FUNCTION public.purchase_requests_sync_last_comment()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if (tg_op = 'INSERT') then
    update public.purchase_requests
       set last_comment_at        = new.created_at,
           last_comment_author_id = new.author_id
     where id = new.request_id;
    return new;
  elsif (tg_op = 'DELETE') then
    -- Si se borra un comment, recalcular el último (puede quedar NULL)
    update public.purchase_requests pr
       set last_comment_at        = sub.last_at,
           last_comment_author_id = sub.last_author
      from (
        select request_id,
               max(created_at) as last_at,
               (array_agg(author_id order by created_at desc))[1] as last_author
          from public.request_comments
         where request_id = old.request_id
         group by request_id
      ) sub
     where pr.id = old.request_id
       and sub.request_id = pr.id;

    -- Si ya no quedan comments, blanquear
    if not exists (select 1 from public.request_comments where request_id = old.request_id) then
      update public.purchase_requests
         set last_comment_at = null,
             last_comment_author_id = null
       where id = old.request_id;
    end if;
    return old;
  end if;
  return null;
end;
$function$;
