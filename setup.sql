-- Run once in Supabase > SQL Editor. CHANGE THE TEACHER PIN BELOW.
create table if not exists hw(kind text, id text, data jsonb not null, primary key(kind,id));
alter table hw enable row level security;
create or replace function hw_api(act text, p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pin constant text := '123321shax';
 s text := p->>'sid'; a jsonb; r jsonb; n int; nm text; x jsonb;
begin
 if act='join' then
  nm := left(trim(regexp_replace(p->>'name','\s+',' ','g')),40);
  if coalesce(nm,'')='' then raise exception 'Enter your name'; end if;
  insert into hw values('s',lower(nm),jsonb_build_object('id',lower(nm),'name',nm)) on conflict do nothing;
  return (select data from hw where kind='s' and id=lower(nm));
 elsif act='home' then
  return (select coalesce(jsonb_agg(jsonb_build_object('id',h.id,'title',h.data->'title','due',h.data->'due',
   'n',jsonb_array_length(h.data->'qs'),'score',res.data->'score') order by h.id desc),'[]')
   from hw h left join hw res on res.kind='r' and res.id=h.id||'|'||s where h.kind='a');
 elsif act in ('open','submit') then
  select data into a from hw where kind='a' and id=p->>'aid';
  if a is null or not exists(select 1 from hw where kind='s' and id=s) then raise exception 'Not found'; end if;
  if act='submit' then
   select count(*) into n from jsonb_array_elements(a->'qs') with ordinality q(v,i) where v->>'answer' = p->'ans'->>(i-1)::int;
   insert into hw values('r',(p->>'aid')||'|'||s,jsonb_build_object('aid',p->>'aid','sid',s,'score',n,'ans',p->'ans')) on conflict do nothing;
  end if;
  select data into r from hw where kind='r' and id=(p->>'aid')||'|'||s;
  if r is null then a := jsonb_set(a,'{qs}',(select jsonb_agg(v-'answer' order by i) from jsonb_array_elements(a->'qs') with ordinality q(v,i))); end if;
  return jsonb_build_object('a',a,'r',r);
 end if;
 if p->>'pin' is distinct from pin then raise exception 'Wrong teacher PIN'; end if;
 if act='put' then
  for x in select * from jsonb_array_elements(p->'items') loop
   insert into hw values(p->>'kind',x->>'id',x) on conflict(kind,id) do update set data=excluded.data;
  end loop;
 elsif act='del' then
  delete from hw where (kind=p->>'kind' and id=p->>'id') or (kind='r' and data->>(case p->>'kind' when 'a' then 'aid' else 'sid' end)=p->>'id');
 end if;
 return (select jsonb_build_object('q',coalesce(jsonb_agg(data) filter(where kind='q'),'[]'),'a',coalesce(jsonb_agg(data) filter(where kind='a'),'[]'),
  's',coalesce(jsonb_agg(data) filter(where kind='s'),'[]'),'r',coalesce(jsonb_agg(data) filter(where kind='r'),'[]')) from hw);
end $$;
grant execute on function hw_api(text,jsonb) to anon;
