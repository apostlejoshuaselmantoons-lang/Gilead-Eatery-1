-- Gilead Eatery database. Run once in Supabase > SQL Editor.
create table public.staff (user_id uuid primary key);
create table public.shop (id int primary key default 1 check (id = 1), address text not null default '', phone text not null default '',
  hours text not null default '', open boolean not null default false);
insert into public.shop default values;
create table public.menu (id uuid primary key default gen_random_uuid(), cat text not null, name text not null, descr text not null default '',
  price numeric not null check (price >= 0), emoji text not null default '🍽️', available boolean not null default true);
create table public.areas (id uuid primary key default gen_random_uuid(), name text not null, fee numeric not null check (fee >= 0));
create table public.orders (id bigint generated always as identity primary key, user_id uuid not null, created_at timestamptz not null default now(),
  items jsonb not null, fee numeric not null, total numeric not null, mode text not null, name text not null, phone text not null,
  area text not null default '', address text not null default '', payment text not null, note text not null default '',
  status text not null default 'Received' check (status in ('Received','Preparing','Ready','On the way','Completed','Cancelled')));

create function public.is_staff() returns boolean language sql stable security definer set search_path = public as
  $$ select exists (select 1 from staff where user_id = auth.uid()) $$;

alter table public.staff enable row level security;
alter table public.shop enable row level security;
alter table public.menu enable row level security;
alter table public.areas enable row level security;
alter table public.orders enable row level security;

create policy read_shop on public.shop for select using (true);
create policy staff_shop on public.shop for update using (is_staff()) with check (is_staff());
create policy read_menu on public.menu for select using (true);
create policy staff_menu on public.menu for all using (is_staff()) with check (is_staff());
create policy read_areas on public.areas for select using (true);
create policy staff_areas on public.areas for all using (is_staff()) with check (is_staff());
create policy read_orders on public.orders for select using (user_id = auth.uid() or is_staff());
create policy staff_orders on public.orders for update using (is_staff()) with check (is_staff());

grant select on public.shop, public.menu, public.areas to anon, authenticated;
grant select on public.orders to authenticated;
grant update on public.shop to authenticated;
grant insert, update, delete on public.menu, public.areas to authenticated;
revoke insert, update, delete on public.orders from anon, authenticated;
grant update (status) on public.orders to authenticated;

-- Customers can only order through this function, so prices and fees are always set by the database.
create function public.place_order(cart jsonb, mode text, name text, phone text, area_id uuid, address text, payment text, note text)
returns bigint language plpgsql security definer set search_path = public as $$
declare line record; dish menu; area areas; items jsonb := '[]'; sum numeric := 0; delivery numeric := 0; new_id bigint;
begin
  if auth.uid() is null then raise exception 'Please restart the app and try again.'; end if;
  if not (select open from shop) then raise exception 'We are closed for orders right now.'; end if;
  if (select count(*) from orders o where o.user_id = auth.uid() and o.created_at > now() - interval '10 minutes') >= 5 then
    raise exception 'Too many orders in a short time. Please call us.'; end if;
  if mode is null or mode not in ('Delivery','Pickup') or payment is null or payment not in ('Cash','Bank transfer') then raise exception 'Invalid order.'; end if;
  if coalesce(length(trim(name)),0) not between 1 and 80 or coalesce(length(trim(phone)),0) not between 7 and 20 then raise exception 'Enter your name and phone number.'; end if;
  if jsonb_typeof(cart) is distinct from 'object' or cart = '{}' then raise exception 'Your cart is empty.'; end if;
  for line in select key, value from jsonb_each_text(cart) loop
    select * into dish from menu m where m.id = line.key::uuid and m.available;
    if not found then raise exception 'A dish in your cart is no longer available.'; end if;
    if line.value::int not between 1 and 50 then raise exception 'Invalid quantity.'; end if;
    items := items || jsonb_build_object('name', dish.name, 'qty', line.value::int, 'price', dish.price);
    sum := sum + dish.price * line.value::int;
  end loop;
  if mode = 'Delivery' then
    select * into area from areas a where a.id = area_id;
    if not found or coalesce(length(trim(address)),0) < 3 then raise exception 'Choose your area and enter your address.'; end if;
    delivery := area.fee;
  end if;
  insert into orders (user_id, items, fee, total, mode, name, phone, area, address, payment, note)
  values (auth.uid(), items, delivery, sum + delivery, mode, trim(name), trim(phone), coalesce(area.name,''), left(coalesce(address,''),200), payment, left(coalesce(note,''),300))
  returning id into new_id;
  return new_id;
end $$;
revoke execute on function public.place_order from public, anon;
grant execute on function public.place_order to authenticated;
