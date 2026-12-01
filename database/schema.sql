
create table public.esnad_members (
 user_id uuid primary key references auth.users(id) on delete cascade,
 display_name text not null
);
create table public.esnad_vehicles (
 id uuid primary key default gen_random_uuid(),
 plate text not null unique check(length(trim(plate))>0),
 model text not null, condition text not null default 'سليمة',
 notes text not null default '',
 created_at timestamptz not null default now()
);
create table public.esnad_cases (
 id uuid primary key default gen_random_uuid(),
 vehicle_id uuid not null references public.esnad_vehicles(id),
 recipient text not null check(length(trim(recipient))>0),
 created_by uuid not null default auth.uid() references auth.users(id),
 created_at timestamptz not null default now(),
 closed_at timestamptz
);
create unique index esnad_one_open on public.esnad_cases(vehicle_id) where closed_at is null;
create table public.esnad_documents (
 id uuid primary key default gen_random_uuid(),
 case_id uuid not null references public.esnad_cases(id),
 stage smallint not null check(stage between 1 and 7),
 pdf_path text not null unique,
 notes text not null default '',
 condition text,
 recorded_by uuid not null default auth.uid() references auth.users(id),
 recorded_at timestamptz not null default now(),
 unique(case_id,stage),
 check(stage not in (2,5) or (condition is not null and length(trim(condition))>0))
);
alter table public.esnad_members enable row level security;
alter table public.esnad_vehicles enable row level security;
alter table public.esnad_cases enable row level security;
alter table public.esnad_documents enable row level security;
revoke all on public.esnad_members,public.esnad_vehicles,public.esnad_cases,public.esnad_documents from anon,authenticated;
grant select on public.esnad_members,public.esnad_vehicles,public.esnad_cases,public.esnad_documents to authenticated;
grant insert(plate,model,condition,notes) on public.esnad_vehicles to authenticated;
grant update(model,notes) on public.esnad_vehicles to authenticated;
grant insert(vehicle_id,recipient) on public.esnad_cases to authenticated;
grant insert(case_id,stage,pdf_path,notes,condition) on public.esnad_documents to authenticated;
create policy esnad_self on public.esnad_members for select to authenticated using(user_id=(select auth.uid()));
create policy esnad_vehicle_read on public.esnad_vehicles for select to authenticated using(exists(select 1 from public.esnad_members where user_id=(select auth.uid())));
create policy esnad_vehicle_add on public.esnad_vehicles for insert to authenticated with check(exists(select 1 from public.esnad_members where user_id=(select auth.uid())));
create policy esnad_vehicle_edit on public.esnad_vehicles for update to authenticated using(exists(select 1 from public.esnad_members where user_id=(select auth.uid()))) with check(exists(select 1 from public.esnad_members where user_id=(select auth.uid())));
create policy esnad_case_read on public.esnad_cases for select to authenticated using(exists(select 1 from public.esnad_members where user_id=(select auth.uid())));
create policy esnad_case_add on public.esnad_cases for insert to authenticated with check(created_by=(select auth.uid()) and closed_at is null and exists(select 1 from public.esnad_members where user_id=(select auth.uid())));
create policy esnad_doc_read on public.esnad_documents for select to authenticated using(exists(select 1 from public.esnad_members where user_id=(select auth.uid())));
create policy esnad_doc_add on public.esnad_documents for insert to authenticated with check(recorded_by=(select auth.uid()) and exists(select 1 from public.esnad_members where user_id=(select auth.uid())));
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('esnad-pdfs','esnad-pdfs',false,5242880,array['application/pdf']);
create policy esnad_pdf_read on storage.objects for select to authenticated using(bucket_id='esnad-pdfs' and exists(select 1 from public.esnad_members where user_id=(select auth.uid())));
create policy esnad_pdf_upload on storage.objects for insert to authenticated with check(bucket_id='esnad-pdfs' and (storage.foldername(name))[1]=(select auth.uid())::text and lower(storage.extension(name))='pdf' and exists(select 1 from public.esnad_members where user_id=(select auth.uid())));
create schema if not exists esnad_private;
revoke all on schema esnad_private from public;
create function esnad_private.validate_document() returns trigger language plpgsql security definer set search_path='' as $$
declare c public.esnad_cases%rowtype; next_stage integer;
begin
 if auth.uid() is null or not exists(select 1 from public.esnad_members where user_id=auth.uid()) or new.recorded_by<>auth.uid() then raise exception 'Unauthorized'; end if;
 select * into c from public.esnad_cases where id=new.case_id for update;
 if not found or c.closed_at is not null then raise exception 'Case unavailable'; end if;
 select coalesce(max(stage),0)+1 into next_stage from public.esnad_documents where case_id=new.case_id;
 if new.stage<>next_stage then raise exception 'Stage out of order'; end if;
 if split_part(new.pdf_path,'/',1)<>auth.uid()::text or not exists(select 1 from storage.objects where bucket_id='esnad-pdfs' and name=new.pdf_path) then raise exception 'PDF missing'; end if;
 if new.stage in (2,5) then update public.esnad_vehicles set condition=new.condition where id=c.vehicle_id; end if;
 if new.stage=7 then update public.esnad_cases set closed_at=now() where id=c.id; end if;
 return new;
end $$;
revoke all on function esnad_private.validate_document() from public,anon,authenticated;
create trigger esnad_document_stage before insert on public.esnad_documents for each row execute function esnad_private.validate_document();
