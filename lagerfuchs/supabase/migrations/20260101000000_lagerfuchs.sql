-- ============================================================
-- Lagerfuchs – komplette Datenbank
-- Einmal im Supabase-Dashboard unter "SQL Editor" einfügen und ausführen.
--
-- Grundsatz: Browser und App dürfen Tabellen nur LESEN (und nur die des
-- eigenen Lagers, per RLS). Jede Änderung läuft über geprüfte Funktionen.
-- ============================================================

create schema if not exists intern;
revoke all on schema intern from public;
grant usage on schema intern to authenticated;

-- Fortlaufende Nummer: jedes Gerät holt nur, was seit dem letzten Mal neu ist.
create sequence intern.rev_seq;

create function intern.setze_rev() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.rev := nextval('intern.rev_seq');
  return new;
end $$;

-- ---------- Tabellen ----------------------------------------
create table public.lager (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 1 and 80),
  erstellt_am timestamptz not null default now(),
  rev bigint not null default 0
);

create table public.mitglieder (
  lager_id uuid not null references public.lager(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  rolle text not null check (rolle in ('admin','mitarbeiter','ansehen')),
  name text not null default '' check (length(name) <= 80),
  email text not null default '',
  seit timestamptz not null default now(),
  primary key (lager_id, user_id)
);
create index on public.mitglieder(user_id);

create table public.einladungen (
  id uuid primary key default gen_random_uuid(),
  lager_id uuid not null references public.lager(id) on delete cascade,
  token text not null unique default replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''),
  rolle text not null check (rolle in ('admin','mitarbeiter','ansehen')),
  laeuft_ab timestamptz not null,
  max_nutzungen int not null default 1 check (max_nutzungen between 1 and 100),
  genutzt int not null default 0,
  erstellt_am timestamptz not null default now()
);
create index on public.einladungen(lager_id);

create table public.orte (
  id uuid primary key,
  lager_id uuid not null references public.lager(id) on delete cascade,
  raum text not null check (length(trim(raum)) between 1 and 60),
  regal text not null default '' check (length(regal) <= 60),
  fach text not null default '' check (length(fach) <= 60),
  geloescht_am timestamptz,
  rev bigint not null default 0,
  unique (id, lager_id)
);
create unique index orte_eindeutig on public.orte (lager_id, lower(raum), lower(regal), lower(fach)) where geloescht_am is null;

create table public.kategorien (
  id uuid primary key,
  lager_id uuid not null references public.lager(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 60),
  geloescht_am timestamptz,
  rev bigint not null default 0,
  unique (id, lager_id)
);
create unique index kategorien_eindeutig on public.kategorien (lager_id, lower(name)) where geloescht_am is null;

create table public.artikel (
  id uuid primary key,
  lager_id uuid not null references public.lager(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 200),
  barcode text check (length(barcode) between 1 and 200),
  einheit text not null default 'Stück' check (length(einheit) between 1 and 30),
  kategorie_id uuid,
  ort_id uuid,
  mindestbestand numeric(14,3) not null default 0 check (mindestbestand >= 0),
  ablauf date,
  foto text check (length(foto) <= 300),
  notiz text not null default '' check (length(notiz) <= 2000),
  bestand numeric(14,3) not null default 0 check (bestand >= 0),
  erstellt_am timestamptz not null default now(),
  geloescht_am timestamptz,
  rev bigint not null default 0,
  unique (id, lager_id),
  foreign key (kategorie_id, lager_id) references public.kategorien(id, lager_id),
  foreign key (ort_id, lager_id) references public.orte(id, lager_id)
);
create unique index artikel_barcode on public.artikel (lager_id, barcode) where barcode is not null and geloescht_am is null;

create table public.buchungen (
  id uuid primary key,
  lager_id uuid not null references public.lager(id) on delete cascade,
  artikel_id uuid not null,
  menge numeric(14,3) not null,           -- tatsächlich gebucht
  angefragt numeric(14,3) not null,       -- gewünscht (kann bei Offline-Konflikten größer sein)
  bestand_danach numeric(14,3) not null,
  art text not null check (art in ('zugang','abgang','anfang','inventur','storno')),
  notiz text not null default '' check (length(notiz) <= 500),
  user_id uuid references auth.users(id) on delete set null,
  user_name text not null default '',
  zeitpunkt timestamptz not null default now(),
  gebucht_am timestamptz not null default now(),
  storno_von uuid unique references public.buchungen(id) on delete cascade,
  rev bigint not null default 0,
  foreign key (artikel_id, lager_id) references public.artikel(id, lager_id) on delete cascade
);
create index on public.buchungen(lager_id, zeitpunkt desc);
create index on public.buchungen(artikel_id);
create index on public.buchungen(user_id);

create table public.einkauf (
  id uuid primary key,
  lager_id uuid not null references public.lager(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 200),
  menge numeric(14,3) not null default 1 check (menge > 0),
  einheit text not null default 'Stück' check (length(einheit) between 1 and 30),
  erledigt boolean not null default false,
  geloescht_am timestamptz,
  rev bigint not null default 0
);

create table public.inventuren (
  id uuid primary key,
  lager_id uuid not null references public.lager(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 100),
  raum text not null default '',
  status text not null default 'offen' check (status in ('offen','abgeschlossen')),
  gestartet_am timestamptz not null default now(),
  abgeschlossen_am timestamptz,
  geloescht_am timestamptz,
  rev bigint not null default 0,
  unique (id, lager_id)
);

create table public.zaehlungen (
  inventur_id uuid not null,
  artikel_id uuid not null,
  lager_id uuid not null references public.lager(id) on delete cascade,
  soll numeric(14,3) not null check (soll >= 0),
  ist numeric(14,3) not null check (ist >= 0),
  gezaehlt_am timestamptz not null default now(),
  user_name text not null default '',
  rev bigint not null default 0,
  primary key (inventur_id, artikel_id),
  foreign key (inventur_id, lager_id) references public.inventuren(id, lager_id) on delete cascade,
  foreign key (artikel_id, lager_id) references public.artikel(id, lager_id) on delete cascade
);

do $$
declare t text;
begin
  foreach t in array array['lager','orte','kategorien','artikel','buchungen','einkauf','inventuren','zaehlungen'] loop
    execute format('create trigger setze_rev before insert or update on public.%I for each row execute function intern.setze_rev()', t);
    if t <> 'lager' then
      execute format('create index on public.%I (lager_id, rev)', t);
    end if;
  end loop;
end $$;

-- ---------- Hilfsfunktionen für die Zugriffsregeln ----------
create function intern.rolle(p_lager uuid) returns text
language sql stable security definer set search_path = '' as $$
  select m.rolle from public.mitglieder m where m.lager_id = p_lager and m.user_id = (select auth.uid())
$$;

create function intern.meine_lager() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select m.lager_id from public.mitglieder m where m.user_id = (select auth.uid())
$$;

-- Fotos liegen unter "<lager_id>/<datei>.jpg"
create function intern.darf_foto(p_pfad text, p_schreiben boolean) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.mitglieder m
    where m.lager_id::text = split_part(p_pfad, '/', 1)
      and m.user_id = (select auth.uid())
      and (not p_schreiben or m.rolle in ('admin','mitarbeiter')))
$$;

-- ---------- RLS: nur eigene Lager sichtbar, kein direktes Schreiben ----------
do $$
declare t text;
begin
  foreach t in array array['lager','mitglieder','einladungen','orte','kategorien','artikel','buchungen','einkauf','inventuren','zaehlungen'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
  foreach t in array array['mitglieder','orte','kategorien','artikel','buchungen','einkauf','inventuren','zaehlungen'] loop
    execute format('create policy "Mitglieder lesen" on public.%I for select to authenticated using (lager_id in (select intern.meine_lager()))', t);
  end loop;
end $$;
create policy "Mitglieder lesen" on public.lager for select to authenticated using (id in (select intern.meine_lager()));
create policy "Admins lesen" on public.einladungen for select to authenticated using (intern.rolle(lager_id) = 'admin');

-- ---------- Buchen: Bestand kann nie unter null fallen ----------
create function intern.buchen(p_lager uuid, p_op jsonb, p_name text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  a public.artikel; b public.buchungen; o public.buchungen;
  v_id uuid := (p_op->>'id')::uuid;
  v_wunsch numeric(14,3) := (p_op->>'menge')::numeric;
  v_storno uuid := (p_op->>'storno_von')::uuid;
  v_art text := p_op->>'art';
  v_neu numeric(14,3);
begin
  select * into a from public.artikel where id = (p_op->>'artikel_id')::uuid and lager_id = p_lager for update;
  if not found then raise exception 'Artikel nicht gefunden' using errcode = 'P0002'; end if;

  -- Schon einmal angekommen? Dann nicht doppelt buchen.
  select * into b from public.buchungen where id = v_id and lager_id = p_lager;
  if found then return jsonb_build_object('artikel', to_jsonb(a), 'buchung', to_jsonb(b)); end if;

  if v_storno is not null then
    select * into o from public.buchungen where id = v_storno and artikel_id = a.id;
    if not found then raise exception 'Buchung nicht gefunden' using errcode = 'P0002'; end if;
    if o.art = 'storno' then raise exception 'Ein Storno kann nicht rückgängig gemacht werden' using errcode = '22023'; end if;
    select * into b from public.buchungen where storno_von = v_storno;
    if found then return jsonb_build_object('artikel', to_jsonb(a), 'buchung', to_jsonb(b)); end if;
    v_wunsch := -o.menge;
    v_art := 'storno';
  elsif v_art = 'storno' then
    raise exception 'Storno ohne Buchung' using errcode = '22023';
  end if;
  if v_wunsch is null or (v_wunsch = 0 and v_storno is null) then
    raise exception 'Menge fehlt' using errcode = '22023';
  end if;

  v_neu := greatest(0, a.bestand + v_wunsch);
  insert into public.buchungen (id, lager_id, artikel_id, menge, angefragt, bestand_danach, art, notiz, user_id, user_name, zeitpunkt, storno_von)
  values (v_id, p_lager, a.id, v_neu - a.bestand, v_wunsch, v_neu, v_art, coalesce(p_op->>'notiz',''),
          auth.uid(), p_name, least(coalesce((p_op->>'zeitpunkt')::timestamptz, now()), now()), v_storno)
  returning * into b;
  update public.artikel set bestand = v_neu where id = a.id returning * into a;
  return jsonb_build_object('artikel', to_jsonb(a), 'buchung', to_jsonb(b));
end $$;

-- ---------- Anlegen / Ändern ----------
create function intern.speichern(p_lager uuid, p_rolle text, p_op jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  t text := p_op->>'tabelle';
  v_id uuid := (p_op->>'id')::uuid;
  w jsonb := p_op->'werte';
  v_neu boolean := coalesce((p_op->>'neu')::boolean, false);
  v_alt uuid; v_jsonb jsonb; v_da boolean;
  ra public.artikel; ro public.orte; rk public.kategorien; re public.einkauf; ri public.inventuren;
begin
  -- Löschen von Stammdaten ist Admins vorbehalten
  if w ? 'geloescht_am' and t <> 'einkauf' and p_rolle <> 'admin' then
    raise exception 'Nur Admins dürfen löschen' using errcode = '42501';
  end if;

  if t = 'artikel' then
    if v_neu then
      select to_jsonb(x) into v_jsonb from public.artikel x where x.id = v_id and x.lager_id = p_lager;
      if found then return jsonb_build_object('zeile', v_jsonb); end if;
      select id into v_alt from public.artikel where lager_id = p_lager and barcode = w->>'barcode' and geloescht_am is null;
      if found then
        select to_jsonb(x) into v_jsonb from public.artikel x where x.id = v_alt;
        return jsonb_build_object('zeile', v_jsonb, 'id_neu', v_alt);
      end if;
      insert into public.artikel (id, lager_id, name, barcode, einheit, kategorie_id, ort_id, mindestbestand, ablauf, foto, notiz)
      values (v_id, p_lager, w->>'name', w->>'barcode', coalesce(w->>'einheit','Stück'), (w->>'kategorie_id')::uuid, (w->>'ort_id')::uuid,
              coalesce((w->>'mindestbestand')::numeric,0), (w->>'ablauf')::date, w->>'foto', coalesce(w->>'notiz',''))
      on conflict (lager_id, barcode) where barcode is not null and geloescht_am is null do nothing
      returning * into ra;
      if not found then  -- gleichzeitig auf einem anderen Gerät angelegt
        select to_jsonb(x), x.id into v_jsonb, v_alt from public.artikel x where x.lager_id = p_lager and x.barcode = w->>'barcode' and x.geloescht_am is null;
        return jsonb_build_object('zeile', v_jsonb, 'id_neu', v_alt);
      end if;
    else
      select * into ra from public.artikel where id = v_id and lager_id = p_lager for update;
      v_da := found;
      if v_da then
        ra := jsonb_populate_record(ra, w - array['id','lager_id','bestand','rev','erstellt_am']);
        update public.artikel set name=ra.name, barcode=ra.barcode, einheit=ra.einheit, kategorie_id=ra.kategorie_id, ort_id=ra.ort_id,
          mindestbestand=ra.mindestbestand, ablauf=ra.ablauf, foto=ra.foto, notiz=ra.notiz, geloescht_am=ra.geloescht_am
        where id = v_id returning * into ra;
      end if;
    end if;
    v_jsonb := to_jsonb(ra);

  elsif t = 'orte' then
    if v_neu then
      select to_jsonb(x) into v_jsonb from public.orte x where x.id = v_id and x.lager_id = p_lager;
      if found then return jsonb_build_object('zeile', v_jsonb); end if;
      insert into public.orte (id, lager_id, raum, regal, fach) values (v_id, p_lager, w->>'raum', coalesce(w->>'regal',''), coalesce(w->>'fach',''))
      on conflict (lager_id, lower(raum), lower(regal), lower(fach)) where geloescht_am is null do nothing returning * into ro;
      if not found then
        select to_jsonb(x), x.id into v_jsonb, v_alt from public.orte x where x.lager_id = p_lager and lower(x.raum) = lower(w->>'raum')
          and lower(x.regal) = lower(coalesce(w->>'regal','')) and lower(x.fach) = lower(coalesce(w->>'fach','')) and x.geloescht_am is null;
        return jsonb_build_object('zeile', v_jsonb, 'id_neu', v_alt);
      end if;
    else
      select * into ro from public.orte where id = v_id and lager_id = p_lager for update;
      v_da := found;
      if v_da then
        ro := jsonb_populate_record(ro, w - array['id','lager_id','rev']);
        update public.orte set raum=ro.raum, regal=ro.regal, fach=ro.fach, geloescht_am=ro.geloescht_am where id = v_id returning * into ro;
        if ro.geloescht_am is not null then update public.artikel set ort_id = null where ort_id = v_id; end if;
      end if;
    end if;
    v_jsonb := to_jsonb(ro);

  elsif t = 'kategorien' then
    if v_neu then
      select to_jsonb(x) into v_jsonb from public.kategorien x where x.id = v_id and x.lager_id = p_lager;
      if found then return jsonb_build_object('zeile', v_jsonb); end if;
      insert into public.kategorien (id, lager_id, name) values (v_id, p_lager, w->>'name')
      on conflict (lager_id, lower(name)) where geloescht_am is null do nothing returning * into rk;
      if not found then
        select to_jsonb(x), x.id into v_jsonb, v_alt from public.kategorien x where x.lager_id = p_lager and lower(x.name) = lower(w->>'name') and x.geloescht_am is null;
        return jsonb_build_object('zeile', v_jsonb, 'id_neu', v_alt);
      end if;
    else
      select * into rk from public.kategorien where id = v_id and lager_id = p_lager for update;
      v_da := found;
      if v_da then
        rk := jsonb_populate_record(rk, w - array['id','lager_id','rev']);
        update public.kategorien set name=rk.name, geloescht_am=rk.geloescht_am where id = v_id returning * into rk;
        if rk.geloescht_am is not null then update public.artikel set kategorie_id = null where kategorie_id = v_id; end if;
      end if;
    end if;
    v_jsonb := to_jsonb(rk);

  elsif t = 'einkauf' then
    if v_neu then
      insert into public.einkauf (id, lager_id, name, menge, einheit) values (v_id, p_lager, w->>'name', coalesce((w->>'menge')::numeric,1), coalesce(w->>'einheit','Stück'))
      on conflict (id) do nothing;
      w := '{}';
    end if;
    select * into re from public.einkauf where id = v_id and lager_id = p_lager for update;
    v_da := found;
    if v_da and not v_neu then
      re := jsonb_populate_record(re, w - array['id','lager_id','rev']);
      update public.einkauf set name=re.name, menge=re.menge, einheit=re.einheit, erledigt=re.erledigt, geloescht_am=re.geloescht_am where id = v_id returning * into re;
    end if;
    v_jsonb := to_jsonb(re);

  elsif t = 'inventuren' then
    if v_neu then
      insert into public.inventuren (id, lager_id, name, raum, gestartet_am)
      values (v_id, p_lager, w->>'name', coalesce(w->>'raum',''), least(coalesce((w->>'gestartet_am')::timestamptz, now()), now()))
      on conflict (id) do nothing;
    end if;
    select * into ri from public.inventuren where id = v_id and lager_id = p_lager for update;
    v_da := found;
    if v_da and not v_neu then
      ri := jsonb_populate_record(ri, w - array['id','lager_id','rev','status','abgeschlossen_am','gestartet_am']);
      update public.inventuren set name=ri.name, geloescht_am=ri.geloescht_am where id = v_id returning * into ri;
    end if;
    v_jsonb := to_jsonb(ri);
  else
    raise exception 'Unbekannte Tabelle' using errcode = '22023';
  end if;

  if v_da is false then raise exception 'Eintrag nicht gefunden' using errcode = 'P0002'; end if;
  return jsonb_build_object('zeile', v_jsonb);
end $$;

create function intern.zaehlen(p_lager uuid, p_op jsonb, p_name text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  i public.inventuren; z public.zaehlungen; v_res jsonb := '{}';
  v_soll numeric := (p_op->>'soll')::numeric; v_ist numeric := (p_op->>'ist')::numeric;
begin
  select * into i from public.inventuren where id = (p_op->>'inventur_id')::uuid and lager_id = p_lager for update;
  if not found then raise exception 'Inventur nicht gefunden' using errcode = 'P0002'; end if;

  if i.status = 'offen' then
    insert into public.zaehlungen (inventur_id, artikel_id, lager_id, soll, ist, gezaehlt_am, user_name)
    values (i.id, (p_op->>'artikel_id')::uuid, p_lager, v_soll, v_ist, least((p_op->>'gezaehlt_am')::timestamptz, now()), p_name)
    on conflict (inventur_id, artikel_id) do update
      set soll = excluded.soll, ist = excluded.ist, gezaehlt_am = excluded.gezaehlt_am, user_name = excluded.user_name
      where excluded.gezaehlt_am >= public.zaehlungen.gezaehlt_am;
  else
    -- Offline gezählt, Inventur inzwischen abgeschlossen: Zählung nachträglich verbuchen, damit nichts verloren geht.
    insert into public.zaehlungen (inventur_id, artikel_id, lager_id, soll, ist, gezaehlt_am, user_name)
    values (i.id, (p_op->>'artikel_id')::uuid, p_lager, v_soll, v_ist, least((p_op->>'gezaehlt_am')::timestamptz, now()), p_name)
    on conflict do nothing;
    if found and v_ist <> v_soll then
      v_res := intern.buchen(p_lager, jsonb_build_object('id', gen_random_uuid(), 'artikel_id', p_op->>'artikel_id', 'menge', v_ist - v_soll,
        'art', 'inventur', 'notiz', left('Nachgezählt: ' || i.name, 500)), p_name);
    end if;
  end if;
  select * into z from public.zaehlungen where inventur_id = i.id and artikel_id = (p_op->>'artikel_id')::uuid;
  return v_res || jsonb_build_object('zaehlung', to_jsonb(z));
end $$;

-- ---------- Abgleich: nimmt alle (auch offline gesammelten) Änderungen an ----------
create function public.abgleich(p_lager uuid, p_ops jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  op jsonb; res jsonb := '[]'; r jsonb; v_rolle text; v_name text;
begin
  select rolle, name into v_rolle, v_name from public.mitglieder where lager_id = p_lager and user_id = auth.uid();
  if v_rolle is null then raise exception 'Kein Zugriff auf dieses Lager' using errcode = '42501'; end if;
  if v_rolle = 'ansehen' then raise exception 'Du darfst dieses Lager nur ansehen' using errcode = '42501'; end if;
  if jsonb_array_length(p_ops) > 500 then raise exception 'Zu viele Änderungen auf einmal' using errcode = '22023'; end if;

  for op in select * from jsonb_array_elements(p_ops) loop
    begin
      r := case op->>'typ'
        when 'buchen' then intern.buchen(p_lager, op, v_name)
        when 'speichern' then intern.speichern(p_lager, v_rolle, op)
        when 'zaehlen' then intern.zaehlen(p_lager, op, v_name)
      end;
      if r is null then raise exception 'Unbekannte Änderung' using errcode = '22023'; end if;
      res := res || jsonb_build_array(r || '{"ok":true}');
    exception
      when serialization_failure or deadlock_detected or lock_not_available then raise;  -- gleich noch einmal versuchen
      when others then
        res := res || jsonb_build_array(jsonb_build_object('ok', false, 'code', sqlstate, 'meldung', sqlerrm));
    end;
  end loop;
  return res;
end $$;

-- ---------- Inventur abschließen ----------
create function public.inventur_abschliessen(p_id uuid) returns int
language plpgsql security definer set search_path = '' as $$
declare i public.inventuren; z record; n int := 0; v_name text;
begin
  select * into i from public.inventuren where id = p_id;
  if not found or intern.rolle(i.lager_id) is distinct from 'admin' then
    raise exception 'Nur Admins dürfen eine Inventur abschließen' using errcode = '42501';
  end if;
  select * into i from public.inventuren where id = p_id for update;
  if i.status = 'abgeschlossen' then return 0; end if;
  select name into v_name from public.mitglieder where lager_id = i.lager_id and user_id = auth.uid();
  for z in select * from public.zaehlungen where inventur_id = p_id and ist <> soll order by artikel_id loop
    perform intern.buchen(i.lager_id, jsonb_build_object('id', gen_random_uuid(), 'artikel_id', z.artikel_id, 'menge', z.ist - z.soll,
      'art', 'inventur', 'notiz', left(i.name, 500)), v_name);
    n := n + 1;
  end loop;
  update public.inventuren set status = 'abgeschlossen', abgeschlossen_am = now() where id = p_id;
  return n;
end $$;

-- ---------- Lager & Team ----------
create function intern.angemeldet() returns uuid
language plpgsql stable security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Bitte zuerst anmelden' using errcode = '42501'; end if;
  return auth.uid();
end $$;

create function intern.nur_admin(p_lager uuid) returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if intern.rolle(p_lager) is distinct from 'admin' then raise exception 'Das dürfen nur Admins' using errcode = '42501'; end if;
end $$;

create function intern.meine_email() returns text
language sql stable security definer set search_path = '' as $$ select coalesce(email,'') from auth.users where id = auth.uid() $$;

create function public.lager_erstellen(p_name text, p_mein_name text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_id uuid; v_uid uuid := intern.angemeldet();
begin
  if (select count(*) from public.mitglieder where user_id = v_uid) >= 50 then
    raise exception 'Höchstens 50 Lager pro Konto' using errcode = '22023';
  end if;
  insert into public.lager (name) values (trim(p_name)) returning id into v_id;
  insert into public.mitglieder (lager_id, user_id, rolle, name, email) values (v_id, v_uid, 'admin', left(trim(p_mein_name),80), intern.meine_email());
  return v_id;
end $$;

create function public.lager_umbenennen(p_lager uuid, p_name text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform intern.nur_admin(p_lager);
  update public.lager set name = trim(p_name) where id = p_lager;
end $$;

create function public.lager_loeschen(p_lager uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform intern.nur_admin(p_lager);
  delete from public.lager where id = p_lager;
end $$;

create function public.einladung_erstellen(p_lager uuid, p_rolle text, p_tage int, p_nutzungen int) returns public.einladungen
language plpgsql security definer set search_path = '' as $$
declare e public.einladungen;
begin
  perform intern.nur_admin(p_lager);
  insert into public.einladungen (lager_id, rolle, laeuft_ab, max_nutzungen)
  values (p_lager, p_rolle, now() + make_interval(days => least(greatest(p_tage,1),30)), p_nutzungen) returning * into e;
  return e;
end $$;

create function public.einladung_loeschen(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform intern.nur_admin((select lager_id from public.einladungen where id = p_id));
  delete from public.einladungen where id = p_id;
end $$;

-- Darf auch ohne Anmeldung gefragt werden: zeigt nur Lagername und Rolle, und nur mit gültigem Link.
create function public.einladung_ansehen(p_token text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('lager', l.name, 'rolle', e.rolle)
  from public.einladungen e join public.lager l on l.id = e.lager_id
  where e.token = p_token and e.laeuft_ab > now() and e.genutzt < e.max_nutzungen
$$;

create function public.einladung_annehmen(p_token text, p_mein_name text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare e public.einladungen; v_uid uuid := intern.angemeldet();
begin
  select * into e from public.einladungen where token = p_token for update;
  if not found then raise exception 'Diese Einladung gibt es nicht (mehr)' using errcode = 'P0002'; end if;
  if exists (select 1 from public.mitglieder where lager_id = e.lager_id and user_id = v_uid) then return e.lager_id; end if;
  if e.laeuft_ab <= now() then raise exception 'Diese Einladung ist abgelaufen' using errcode = '22023'; end if;
  if e.genutzt >= e.max_nutzungen then raise exception 'Diese Einladung wurde schon benutzt' using errcode = '22023'; end if;
  insert into public.mitglieder (lager_id, user_id, rolle, name, email) values (e.lager_id, v_uid, e.rolle, left(trim(p_mein_name),80), intern.meine_email());
  update public.einladungen set genutzt = genutzt + 1 where id = e.id;
  update public.lager set name = name where id = e.lager_id;  -- weckt die anderen Geräte
  return e.lager_id;
end $$;

-- Verhindert, dass ein Lager ohne Admin zurückbleibt.
create function intern.pruefe_letzter_admin(p_lager uuid, p_user uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.mitglieder where lager_id = p_lager and rolle = 'admin' and user_id <> p_user) then
    raise exception 'Es muss mindestens ein Admin übrig bleiben' using errcode = '22023';
  end if;
end $$;

create function public.mitglied_rolle(p_lager uuid, p_user uuid, p_rolle text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform 1 from public.lager where id = p_lager for update;
  perform intern.nur_admin(p_lager);
  if p_rolle <> 'admin' then perform intern.pruefe_letzter_admin(p_lager, p_user); end if;
  update public.mitglieder set rolle = p_rolle where lager_id = p_lager and user_id = p_user;
  update public.lager set name = name where id = p_lager;  -- weckt die anderen Geräte
end $$;

create function public.mitglied_entfernen(p_lager uuid, p_user uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform 1 from public.lager where id = p_lager for update;
  if p_user is distinct from auth.uid() then perform intern.nur_admin(p_lager); end if;
  if not exists (select 1 from public.mitglieder where lager_id = p_lager and user_id = p_user) then return; end if;
  perform intern.pruefe_letzter_admin(p_lager, p_user);
  delete from public.mitglieder where lager_id = p_lager and user_id = p_user;
  update public.lager set name = name where id = p_lager;
end $$;

create function public.mein_name(p_name text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.mitglieder set name = left(trim(p_name),80) where user_id = intern.angemeldet();
  update public.lager set name = name where id in (select intern.meine_lager());
end $$;

-- Welche Lager würden mit dem Konto gelöscht? (für Fotos und Hinweistext)
create function public.konto_vorschau() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'wird_geloescht', coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'name', l.name)) filter (where andere = 0), '[]'),
    'blockiert', coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'name', l.name)) filter (where andere > 0 and m.rolle = 'admin' and andere_admins = 0), '[]'))
  from public.mitglieder m join public.lager l on l.id = m.lager_id,
  lateral (select count(*) andere, count(*) filter (where x.rolle = 'admin') andere_admins
           from public.mitglieder x where x.lager_id = m.lager_id and x.user_id <> m.user_id) z
  where m.user_id = (select auth.uid())
$$;

create function public.konto_loeschen() returns void
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := intern.angemeldet(); v jsonb;
begin
  perform 1 from public.lager where id in (select intern.meine_lager()) order by id for update;
  v := public.konto_vorschau();
  if jsonb_array_length(v->'blockiert') > 0 then
    raise exception 'Bitte ernenne zuerst einen anderen Admin für: %', (select string_agg(x->>'name', ', ') from jsonb_array_elements(v->'blockiert') x) using errcode = '22023';
  end if;
  delete from public.lager where id in (select (x->>'id')::uuid from jsonb_array_elements(v->'wird_geloescht') x);
  update public.zaehlungen z set user_name = 'Gelöschtes Konto'
    from public.mitglieder m where m.user_id = v_uid and z.lager_id = m.lager_id and z.user_name = m.name;
  update public.buchungen set user_name = 'Gelöschtes Konto' where user_id = v_uid;
  update public.lager set name = name where id in (select intern.meine_lager());
  delete from auth.users where id = v_uid;
end $$;

-- ---------- Ausführungsrechte: standardmäßig niemand ----------
revoke execute on all functions in schema intern from public, anon, authenticated;
grant execute on function intern.rolle(uuid), intern.meine_lager(), intern.darf_foto(text, boolean) to authenticated;

do $$
declare f text;
begin
  foreach f in array array[
    'abgleich(uuid,jsonb)','inventur_abschliessen(uuid)','lager_erstellen(text,text)','lager_umbenennen(uuid,text)','lager_loeschen(uuid)',
    'einladung_erstellen(uuid,text,int,int)','einladung_loeschen(uuid)','einladung_ansehen(text)','einladung_annehmen(text,text)',
    'mitglied_rolle(uuid,uuid,text)','mitglied_entfernen(uuid,uuid)','mein_name(text)','konto_vorschau()','konto_loeschen()'] loop
    execute format('revoke execute on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
grant execute on function public.einladung_ansehen(text) to anon;

-- ---------- Fotos (nicht öffentlich) ----------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fotos', 'fotos', false, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

create policy "Lagerfuchs Fotos lesen" on storage.objects for select to authenticated
  using (bucket_id = 'fotos' and intern.darf_foto(name, false));
create policy "Lagerfuchs Fotos hochladen" on storage.objects for insert to authenticated
  with check (bucket_id = 'fotos' and intern.darf_foto(name, true));
create policy "Lagerfuchs Fotos ersetzen" on storage.objects for update to authenticated
  using (bucket_id = 'fotos' and intern.darf_foto(name, true)) with check (bucket_id = 'fotos' and intern.darf_foto(name, true));
create policy "Lagerfuchs Fotos löschen" on storage.objects for delete to authenticated
  using (bucket_id = 'fotos' and intern.darf_foto(name, true));

-- ---------- Echtzeit: Änderungen sofort auf allen Geräten ----------
alter publication supabase_realtime add table
  public.lager, public.orte, public.kategorien, public.artikel, public.buchungen, public.einkauf, public.inventuren, public.zaehlungen;
