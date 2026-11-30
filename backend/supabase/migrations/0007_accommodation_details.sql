-- Richer accommodation listings: a labelled photo tour, room types with their
-- own prices and vacancies, amenities, who may stay, distance and a map link,
-- bills and deposit, house rules, the owner (so they can edit), student
-- reviews, and scam/incorrect-listing reports.

create type accommodation_gender as enum ('mixed', 'female', 'male');

alter table accommodation_listings
  add column publisher_id uuid references profiles (id) on delete set null,
  -- Parallel to image_urls: image_labels[i] says what image_urls[i] shows
  -- ('exterior', 'room', 'bathroom', 'kitchen', 'common_area', 'compound',
  -- 'other'). image_urls[1] is the cover photo.
  add column image_labels text[] not null default '{}',
  add column amenities text[] not null default '{}',
  -- [{label, occupants, price, available, self_contained}]. `price` on the
  -- listing itself stays as the cheapest option, for sorting and for older
  -- clients that only read `price`.
  add column room_options jsonb not null default '[]'::jsonb,
  add column gender_policy accommodation_gender not null default 'mixed',
  add column distance_km numeric(5, 1),
  add column map_url text,
  add column whatsapp_phone text,
  add column bills_included boolean not null default false,
  add column deposit integer,
  add column house_rules text,
  add column rating numeric(3, 1) not null default 0,
  add column rating_count integer not null default 0,
  add column created_at timestamptz not null default now(),
  add column updated_at timestamptz not null default now();

-- Existing listings: the owner is whoever published them.
update accommodation_listings a
  set publisher_id = s.publisher_id
  from publisher_submissions s
  where s.type = 'accommodation' and s.content_id = a.id and a.publisher_id is null;

-- Previously publishers could set this flag themselves. Treat those claims
-- as unverified until university staff recheck them in the admin portal.
update accommodation_listings set is_gazetted = false where is_gazetted = true;

create index on accommodation_listings (publisher_id);

-- ── Reviews ──────────────────────────────────────────────────────────────
create table accommodation_reviews (
  listing_id uuid not null references accommodation_listings (id) on delete cascade,
  user_id uuid not null references profiles (id) on delete cascade,
  user_name text,
  stars smallint not null check (stars between 1 and 5),
  comment text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (listing_id, user_id)
);

create index on accommodation_reviews (listing_id, updated_at desc);

-- Same shape as rate_transport_provider: one review per user per listing,
-- reviewing again replaces it, and the average is recomputed from the rows.
create or replace function rate_accommodation(
  p_listing_id uuid, p_user_id uuid, p_user_name text, p_stars integer, p_comment text
) returns json language plpgsql as $$
declare
  avg_stars numeric;
  total integer;
begin
  perform 1 from accommodation_listings where id = p_listing_id for update;
  if not found then
    return json_build_object('status', 'not_found');
  end if;

  insert into accommodation_reviews (listing_id, user_id, user_name, stars, comment)
    values (p_listing_id, p_user_id, p_user_name, p_stars, p_comment)
  on conflict (listing_id, user_id)
    do update set stars = excluded.stars, comment = excluded.comment,
                  user_name = excluded.user_name, updated_at = now();

  select round(avg(stars)::numeric, 1), count(*) into avg_stars, total
    from accommodation_reviews where listing_id = p_listing_id;
  update accommodation_listings set rating = avg_stars, rating_count = total
    where id = p_listing_id;
  return json_build_object('status', 'ok', 'rating', avg_stars, 'rating_count', total);
end;
$$;

-- ── Reports ──────────────────────────────────────────────────────────────
create table accommodation_reports (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references accommodation_listings (id) on delete cascade,
  reporter_id uuid references profiles (id) on delete set null,
  reason text not null,  -- 'scam' | 'wrong_info' | 'unavailable' | 'inappropriate' | 'other'
  details text,
  created_at timestamptz not null default now()
);

create index on accommodation_reports (listing_id);

alter table accommodation_reviews enable row level security;
alter table accommodation_reports enable row level security;
