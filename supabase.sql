-- 1) Tabela: a regra "unique" impede duas reservas no mesmo dia e horário
create table public.agendamentos (
  id         bigint generated always as identity primary key,
  data       date not null,
  hora       time not null,
  nome       text not null,
  servicos   text not null default '',
  obs        text not null default '',
  criado_em  timestamptz not null default now(),
  unique (data, hora)
);

-- 2) Segurança: o público não lê nem altera a tabela diretamente
alter table public.agendamentos enable row level security;
revoke all on public.agendamentos from anon, authenticated;

-- 3) O site só enxerga os horários ocupados (sem nomes de clientes)
create function public.horarios_ocupados(p_data date)
returns setof text
language sql security definer set search_path = ''
as $$
  select to_char(hora, 'HH24:MI') from public.agendamentos where data = p_data;
$$;

-- 4) Única forma de o site gravar uma reserva
create function public.reservar(p_data date, p_hora time, p_nome text, p_servicos text, p_obs text)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if p_data + p_hora <= (now() at time zone 'America/Sao_Paulo') then
    raise exception 'Horário já passou';
  end if;
  -- Mantenha igual ao DIAS_ABERTOS, ABRE, FECHA e INTERVALO do site
  if extract(dow from p_data) not in (2,3,4,5,6)
     or p_hora < '09:00' or p_hora >= '19:00'
     or extract(minute from p_hora) not in (0,30) or extract(second from p_hora) <> 0 then
    raise exception 'Fora do horário de funcionamento';
  end if;
  if char_length(trim(p_nome)) not between 1 and 80
     or char_length(p_servicos) > 300 or char_length(p_obs) > 500 then
    raise exception 'Dados inválidos';
  end if;
  insert into public.agendamentos (data, hora, nome, servicos, obs)
  values (p_data, p_hora, trim(p_nome), p_servicos, p_obs);
end;
$$;

revoke execute on function public.horarios_ocupados(date) from public;
revoke execute on function public.reservar(date, time, text, text, text) from public;
grant execute on function public.horarios_ocupados(date) to anon;
grant execute on function public.reservar(date, time, text, text, text) to anon;
