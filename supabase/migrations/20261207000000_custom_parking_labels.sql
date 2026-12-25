-- Apartment choices are shortcuts. Each record may carry its own labels.
create or replace function public.create_parking_record_and_set_latest(p_vehicle_id uuid,p_floor text,p_zone text,p_spot text default '',p_note text default '',p_idempotency_key uuid default gen_random_uuid())
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=private.require_user(); r public.parking_records;
begin
 perform 1 from public.vehicles where id=p_vehicle_id for update;
 if not public.is_vehicle_member(p_vehicle_id) then raise exception '차량 구성원만 기록할 수 있습니다.' using errcode='42501'; end if;
 -- Explicit Unicode ranges keep validation independent of the database locale.
 if p_idempotency_key is null or exists (
   select 1 from unnest(array[p_floor,p_zone]) as labels(label)
   where label is null or char_length(label) not between 1 and 20
      or label ~ U&'[\0001-\001f\007f-\009f\2028\2029]'
      or label <> btrim(label, U&' \00a0\1680\2000\2001\2002\2003\2004\2005\2006\2007\2008\2009\200a\202f\205f\3000\feff')
 ) or p_spot is null or char_length(p_spot)>20
 or p_note is null or char_length(p_note)>500 then raise exception '주차 위치 입력값을 확인해 주세요.' using errcode='22023'; end if;
 select * into r from public.parking_records where vehicle_id=p_vehicle_id and created_by=u and idempotency_key=p_idempotency_key;
 if r.id is not null then
  if (r.floor,r.zone,r.spot,r.note) is distinct from (p_floor,p_zone,btrim(p_spot),btrim(p_note)) then raise exception '같은 저장 요청의 내용이 변경되었습니다.' using errcode='22023'; end if;
  return to_jsonb(r);
 end if;
 insert into public.parking_records(vehicle_id,floor,zone,spot,note,created_by,created_at,idempotency_key)
 values(p_vehicle_id,p_floor,p_zone,btrim(p_spot),btrim(p_note),u,clock_timestamp(),p_idempotency_key) returning * into r;
 update public.vehicles set latest_parking_record_id=r.id where id=p_vehicle_id;
 return to_jsonb(r);
end $$;
