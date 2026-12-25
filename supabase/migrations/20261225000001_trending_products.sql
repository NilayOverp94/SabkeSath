-- Real-data "Trending in your hostel" RPC.
-- Returns ONLY aggregated product counts from real verified/delivered orders.
-- Zero personal/user data exposed; safe for anon & authenticated browsing.
-- Returns an empty result set when there are no real orders yet.

create or replace function public.get_trending_products(
  p_limit int default 8,
  p_days int default 14
)
returns table (
  product_id uuid,
  order_count bigint,
  total_qty bigint
)
language sql
stable
security definer
set search_path = public
as $$
  select
    oi.product_id,
    count(distinct oi.order_id)::bigint as order_count,
    coalesce(sum(oi.quantity), 0)::bigint as total_qty
  from public.order_items oi
  join public.orders o on o.id = oi.order_id
  join public.products p on p.id = oi.product_id
  where oi.product_id is not null
    and p.in_stock = true
    and p.is_archived = false
    and o.status in (
      'verified_queued',
      'slot_locked',
      'ordered_on_platform',
      'out_for_delivery',
      'delivered',
      'rolled_over'
    )
    and o.created_at >= now() - make_interval(days => greatest(1, least(p_days, 90)))
  group by oi.product_id
  order by order_count desc, total_qty desc
  limit greatest(1, least(p_limit, 24));
$$;

grant execute on function public.get_trending_products(int, int) to anon, authenticated;
