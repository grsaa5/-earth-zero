create extension if not exists postgis with schema extensions;
create table public.catalog (
 id uuid primary key default gen_random_uuid(),
 name_ar text not null, name_en text not null, category text not null,
 model_url text not null, license text not null,
 radius_m double precision not null check(radius_m between 0.1 and 500),
 enabled boolean not null default false
);
create table public.placements (
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references auth.users(id),
 asset_id uuid not null references public.catalog(id),
 longitude double precision not null check(longitude between -180 and 180),
 latitude double precision not null check(latitude between -90 and 90),
 heading double precision not null check(heading >= 0 and heading < 360),
 radius_m double precision not null,
 location extensions.geography(Point,4326) not null,
 created_at timestamptz not null default now(),
 build_day date not null,
 unique(owner_id,build_day)
);
create index placements_location_idx on public.placements using gist(location);
alter table public.catalog enable row level security;
alter table public.placements enable row level security;
create policy catalog_read on public.catalog for select using(enabled);
create policy world_read on public.placements for select using(true);
revoke insert,update,delete on public.placements from anon,authenticated;
revoke insert,update,delete on public.catalog from anon,authenticated;
create or replace function public.place_asset(p_asset uuid,p_lon double precision,p_lat double precision,p_heading double precision)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
 u uuid := auth.uid();
 a public.catalog%rowtype;
 loc extensions.geography;
 result uuid;
begin
 if u is null then raise exception 'Authentication required'; end if;
 if p_lon is null or p_lat is null or p_heading is null or not(p_lon between -180 and 180 and p_lat between -90 and 90 and p_heading >= 0 and p_heading < 360) then raise exception 'Invalid coordinates or heading'; end if;
 select * into a from public.catalog where id=p_asset and enabled;
 if not found then raise exception 'Asset unavailable'; end if;
 -- Serialize placements to prevent concurrent overlap; replace with spatial locks at scale.
 perform pg_catalog.pg_advisory_xact_lock(817362);
 if exists(select 1 from public.placements where owner_id=u and build_day=(now() at time zone 'UTC')::date) then raise exception 'Daily build already used'; end if;
 loc := extensions.st_setsrid(extensions.st_makepoint(p_lon,p_lat),4326)::extensions.geography;
 if exists(select 1 from public.placements p where extensions.st_dwithin(p.location,loc,a.radius_m+500) and extensions.st_dwithin(p.location,loc,a.radius_m+p.radius_m)) then raise exception 'Location occupied'; end if;
 insert into public.placements(owner_id,asset_id,longitude,latitude,heading,radius_m,location,build_day)
 values(u,a.id,p_lon,p_lat,p_heading,a.radius_m,loc,(now() at time zone 'UTC')::date) returning id into result;
 return result;
end $$;
revoke all on function public.place_asset(uuid,double precision,double precision,double precision) from public;
grant execute on function public.place_asset(uuid,double precision,double precision,double precision) to authenticated;
