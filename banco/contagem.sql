-- Contagem da página /comecar: um total por dia, anúncio e tipo. Sem dado pessoal.
create table public.site_contagem (
  dia    date not null,
  origem text not null,
  evento text not null check (evento in ('visita', 'automatico', 'clique')),
  total  integer not null default 0,
  primary key (dia, origem, evento)
);

-- Ninguém lê nem escreve direto pelo site; só a função abaixo soma.
alter table public.site_contagem enable row level security;
revoke all on public.site_contagem from anon, authenticated;

create function public.contar_site(p_evento text, p_origem text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_dia date := (now() at time zone 'America/Sao_Paulo')::date;
  v_origem text := p_origem;
begin
  if p_evento is null or p_evento not in ('visita', 'automatico', 'clique') then
    return;
  end if;
  if v_origem is null or v_origem !~ '^[a-z0-9_-]{1,40}$' then
    v_origem := 'sem-nome';
  end if;
  -- Trava contra abuso: no máximo 50 nomes de anúncio por dia, o resto vira "outros".
  if not exists (select 1 from public.site_contagem where dia = v_dia and origem = v_origem)
     and (select count(distinct origem) from public.site_contagem where dia = v_dia) >= 50 then
    v_origem := 'outros';
  end if;
  insert into public.site_contagem as c (dia, origem, evento, total)
  values (v_dia, v_origem, p_evento, 1)
  on conflict (dia, origem, evento) do update set total = c.total + 1;
end;
$$;

revoke all on function public.contar_site(text, text) from public;
grant execute on function public.contar_site(text, text) to anon, authenticated;
