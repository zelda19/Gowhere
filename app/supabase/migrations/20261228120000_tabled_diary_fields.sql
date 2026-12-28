alter table public.place_visits
  add column if not exists review_note text,
  add column if not exists dishes jsonb not null default '[]'::jsonb,
  add column if not exists photo_url text;

notify pgrst, 'reload schema';
