-- Дополнение к setup.sql: защищённые сообщения адвент-календаря.
-- Дата открытия определяется сервером по UTC, а не часами браузера.
create table if not exists public.advent_calendars (
 id uuid primary key default gen_random_uuid(),
 recipient text not null check (length(recipient) between 1 and 50),
 sender text not null default '' check (length(sender) <= 50),
 start_date date not null,
 theme text not null check (theme in ('gifts','night','kraft','hearts')),
 created_at timestamptz not null default now()
);
create table if not exists public.advent_windows (
 calendar_id uuid not null references public.advent_calendars(id) on delete cascade,
 day_number integer not null check (day_number between 1 and 31),
 message text not null check (length(message) <= 1000),
 primary key(calendar_id, day_number)
);
alter table public.advent_calendars enable row level security;
alter table public.advent_windows enable row level security;
revoke all on public.advent_calendars, public.advent_windows from anon, authenticated;
create or replace function public.advent_create(p_recipient text,p_sender text,p_start date,p_theme text,p_messages jsonb)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_id uuid; item jsonb; n integer := 0;
begin
 if p_recipient is null or length(trim(p_recipient)) not between 1 and 50 or length(coalesce(p_sender,'')) > 50 or p_start is null or p_theme not in ('gifts','night','kraft','hearts') or jsonb_typeof(p_messages) <> 'array' or jsonb_array_length(p_messages) not between 1 and 31 then raise exception 'Invalid calendar'; end if;
 insert into public.advent_calendars(recipient,sender,start_date,theme) values(trim(p_recipient),coalesce(p_sender,''),p_start,p_theme) returning id into v_id;
 for item in select value from jsonb_array_elements(p_messages) loop
   n := n+1;
   if jsonb_typeof(item) <> 'string' or length(item #>> '{}') > 1000 then raise exception 'Invalid message'; end if;
   insert into public.advent_windows(calendar_id,day_number,message) values(v_id,n,item #>> '{}');
 end loop;
 return v_id;
end $$;
create or replace function public.advent_get(p_id uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
 select jsonb_build_object('recipient',c.recipient,'sender',c.sender,'start',c.start_date,'theme',c.theme,
 'windows',coalesce((select jsonb_agg(jsonb_build_object('day',w.day_number,'date',c.start_date + (w.day_number - 1), 'open', c.start_date + (w.day_number - 1) <= (now() at time zone 'UTC')::date, 'message',case when c.start_date + (w.day_number - 1) <= (now() at time zone 'UTC')::date then w.message else null end) order by w.day_number) from public.advent_windows w where w.calendar_id=c.id),'[]'::jsonb)) from public.advent_calendars c where c.id=p_id;
$$;
revoke all on function public.advent_create(text,text,date,text,jsonb), public.advent_get(uuid) from public;
grant execute on function public.advent_create(text,text,date,text,jsonb), public.advent_get(uuid) to anon, authenticated;
