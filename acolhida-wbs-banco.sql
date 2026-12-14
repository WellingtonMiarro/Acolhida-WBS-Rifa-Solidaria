-- =====================================================================
-- ACOLHIDA WBS – RIFA SOLIDÁRIA · Script de criação do banco (Supabase)
-- Cole TUDO no Supabase > SQL Editor > New query e clique em RUN.
-- =====================================================================

-- 1) TABELAS ----------------------------------------------------------
create table if not exists public.participants (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  turma text default '',
  emoji text default '😎',
  created_at timestamptz default now()
);

create table if not exists public.sales (
  id uuid primary key default gen_random_uuid(),
  participant_id uuid not null references public.participants(id) on delete cascade,
  qty int not null check (qty > 0),
  note text default '',
  proofs jsonb default '[]'::jsonb,
  by_name text default '',
  created_at timestamptz default now()
);

create table if not exists public.cheers (
  participant_id uuid references public.participants(id) on delete cascade,
  emoji text not null,
  n int not null default 0,
  primary key (participant_id, emoji)
);

create table if not exists public.config (
  id int primary key default 1,
  meta int not null default 2000
);
insert into public.config (id, meta) values (1, 2000) on conflict (id) do nothing;

-- 2) SEGURANÇA: só a coordenação logada lê e altera os dados ----------
alter table public.participants enable row level security;
alter table public.sales        enable row level security;
alter table public.cheers       enable row level security;
alter table public.config       enable row level security;

drop policy if exists "coord participants" on public.participants;
drop policy if exists "coord sales" on public.sales;
drop policy if exists "coord cheers" on public.cheers;
drop policy if exists "coord config" on public.config;
create policy "coord participants" on public.participants for all to authenticated using (true) with check (true);
create policy "coord sales"        on public.sales        for all to authenticated using (true) with check (true);
create policy "coord cheers"       on public.cheers       for select to authenticated using (true);
create policy "coord config"       on public.config       for all to authenticated using (true) with check (true);

-- permissões de tabela para a coordenação logada (as políticas acima continuam valendo)
grant select, insert, update, delete on public.participants, public.sales, public.config to authenticated;
grant select on public.cheers to authenticated;

-- 3) RANKING PÚBLICO: só nomes e posições (sem quantidades) -----------
create or replace function public.public_ranking()
returns table (id uuid, name text, turma text, emoji text)
language sql security definer set search_path = public as $$
  select p.id, p.name, p.turma, p.emoji
  from participants p join sales s on s.participant_id = p.id
  group by p.id
  order by sum(s.qty) desc, p.name
  limit 5
$$;

create or replace function public.public_cheers()
returns table (participant_id uuid, emoji text, n int)
language sql security definer set search_path = public as $$
  select c.participant_id, c.emoji, c.n from cheers c
  where c.participant_id in (select r.id from public_ranking() r)
$$;

create or replace function public.cheer(pid uuid, emo text)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if emo not in ('👏','🔥','💖') then return; end if;
  if pid not in (select r.id from public_ranking() r) then return; end if;
  insert into cheers (participant_id, emoji, n) values (pid, emo, 1)
  on conflict (participant_id, emoji) do update set n = cheers.n + 1;
end $$;

revoke all on function public.public_ranking() from public;
revoke all on function public.public_cheers() from public;
revoke all on function public.cheer(uuid, text) from public;
grant execute on function public.public_ranking() to anon, authenticated;
grant execute on function public.public_cheers() to anon, authenticated;
grant execute on function public.cheer(uuid, text) to anon, authenticated;

-- 4) PASTA DOS COMPROVANTES (privada) --------------------------------
insert into storage.buckets (id, name, public)
values ('comprovantes', 'comprovantes', false)
on conflict (id) do nothing;

drop policy if exists "coord comprovantes" on storage.objects;
create policy "coord comprovantes" on storage.objects for all to authenticated
  using (bucket_id = 'comprovantes') with check (bucket_id = 'comprovantes');

-- 5) OS 43 ACOLHEDORES ------------------------------------------------
insert into public.participants (name, emoji)
select v.name, v.emoji from (values
  ('Alexandre da Silva Costa','😎'),
  ('Alicia Gomes Rodrigues','🦁'),
  ('Ana Beatriz Soares Ferraz','🐯'),
  ('Ana Clara Teodoro Leandro Fernandes','🦊'),
  ('Ana Julia Aparecida Romano Calisto','🐼'),
  ('Ana Karini Soares Pereira','🐸'),
  ('Ana Khetelin Pantaleao Baez','🦄'),
  ('Ana Sophia Marques Dos Reis Silva','🐙'),
  ('Beatriz Mendes de Oliveira','🚀'),
  ('Danilo Augusto Vieira Boastik','⚡'),
  ('Edson Abrante Santos do Nascimento','🌟'),
  ('Eduarda Finamor da Silva','🔥'),
  ('Eduardo Partzlaff de Souza','🎸'),
  ('Eloá Beatriz Alves da Cunha','⚽'),
  ('Ellen da Rosa Aguilera','🎮'),
  ('Enzo Moreira de Oliveira','🌈'),
  ('Ester Gonçalves de Souza','😎'),
  ('Felipe Pereira da Silva','🦁'),
  ('Fernanda Kamilly Arguelho Coronel','🐯'),
  ('Fernanda Victória Porcino Paim','🦊'),
  ('Geovanna Eloah Gonçalves de Almeida','🐼'),
  ('Isabela Rezende Ramires','🐸'),
  ('Isabella Caroline Ricardino Machado','🦄'),
  ('Izabelly Pungilo Moreira','🐙'),
  ('Julia Marcelly da Silva Barreto','🚀'),
  ('Julia Pereira Sobrinho','⚡'),
  ('Letícia Campos Dias','🌟'),
  ('Lucas Israel Monson da Cunha','🔥'),
  ('Manuella Coura Araujo','🎸'),
  ('Marcus Vinicius Pessoa Ferreira','⚽'),
  ('Maria Luiza Lubas de Oliveira','🎮'),
  ('Mariany Marques Dos Santos','🌈'),
  ('Maryeli Steffany de Lima Ferreira','😎'),
  ('Mateus de Souza Goveia','🦁'),
  ('Matheus Morinigo de Freitas Pereira','🐯'),
  ('Paulo Eduardo Rangel Braga','🦊'),
  ('Rafaela Filho Machado','🐼'),
  ('Raphael Vinicios Machado Além','🐸'),
  ('Ruan Felipe Vilalba Neves','🦄'),
  ('Ryan de Lara Corrêa dos Santos','🐙'),
  ('Ryan Lucas da Silva','🚀'),
  ('Vitor Gabriel Padilha Ramires','⚡'),
  ('Yasmim Vitoria Silveira Lima','🌟')
) as v(name, emoji)
where not exists (select 1 from public.participants p where lower(p.name) = lower(v.name));

-- Pronto! Confira: select count(*) from public.participants;  -- deve dar 43
