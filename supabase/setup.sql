-- Выполните один раз в Supabase SQL Editor. Таблицы не доступны напрямую из API.
create extension if not exists pgcrypto with schema extensions;
create table if not exists public.wishlist_lists (
  id uuid primary key default gen_random_uuid(),
  owner_hash text not null,
  name text not null check (char_length(name) between 1 and 50),
  occasion text not null default '',
  event_date text not null default '',
  created_at timestamptz not null default now()
);
create table if not exists public.wishlist_items (
  id uuid primary key default gen_random_uuid(),
  list_id uuid not null references public.wishlist_lists(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 120),
  link text not null default '' check (char_length(link) <= 2048),
  reserved boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.wishlist_lists enable row level security;
alter table public.wishlist_items enable row level security;
revoke all on public.wishlist_lists, public.wishlist_items from anon, authenticated;

create or replace function public.wishes_create(p_name text, p_occasion text, p_date text, p_owner text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
 if length(p_owner) < 40 then raise exception 'Invalid owner key'; end if;
 insert into public.wishlist_lists(name, occasion, event_date, owner_hash)
 values (left(trim(p_name),50), left(coalesce(p_occasion,''),50), left(coalesce(p_date,''),50), encode(extensions.digest(p_owner, 'sha256'),'hex')) returning id into v_id;
 return v_id;
end $$;
create or replace function public.wishes_get(p_id uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
 select jsonb_build_object('id',l.id,'name',l.name,'occasion',l.occasion,'date',l.event_date,
 'wishes',coalesce((select jsonb_agg(jsonb_build_object('id',i.id,'name',i.title,'link',i.link,'reserved',i.reserved) order by i.created_at) from public.wishlist_items i where i.list_id=l.id),'[]'::jsonb))
 from public.wishlist_lists l where l.id=p_id;
$$;
create or replace function public.wishes_add(p_id uuid, p_owner text, p_title text, p_link text)
returns void language plpgsql security definer set search_path = '' as $$
begin
 if not exists(select 1 from public.wishlist_lists where id=p_id and owner_hash=encode(extensions.digest(p_owner,'sha256'),'hex')) then raise exception 'Access denied'; end if;
 if length(trim(p_title))=0 or length(p_title)>120 or length(coalesce(p_link,''))>2048 then raise exception 'Invalid item'; end if;
 if p_link <> '' and p_link !~* '^https?://' then raise exception 'Invalid link'; end if;
 insert into public.wishlist_items(list_id,title,link) values(p_id,trim(p_title),coalesce(p_link,''));
end $$;
create or replace function public.wishes_remove(p_id uuid, p_owner text, p_item uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
 if not exists(select 1 from public.wishlist_lists where id=p_id and owner_hash=encode(extensions.digest(p_owner,'sha256'),'hex')) then raise exception 'Access denied'; end if;
 delete from public.wishlist_items where id=p_item and list_id=p_id;
end $$;
create or replace function public.wishes_reserve(p_id uuid, p_item uuid)
returns boolean language plpgsql security definer set search_path = '' as $$
begin
 update public.wishlist_items set reserved=true where list_id=p_id and id=p_item and reserved=false;
 return found;
end $$;
revoke all on function public.wishes_create(text,text,text,text), public.wishes_get(uuid), public.wishes_add(uuid,text,text,text), public.wishes_remove(uuid,text,uuid), public.wishes_reserve(uuid,uuid) from public;
grant execute on function public.wishes_create(text,text,text,text), public.wishes_get(uuid), public.wishes_add(uuid,text,text,text), public.wishes_remove(uuid,text,uuid), public.wishes_reserve(uuid,uuid) to anon, authenticated;
