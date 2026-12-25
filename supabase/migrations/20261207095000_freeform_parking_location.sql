-- Existing records keep their structured fields. A freeform record has one
-- display value. Older apps read the same text from their floor headline.
alter table public.parking_records
  add column location_label text,
  drop constraint parking_records_floor_check,
  drop constraint parking_records_zone_check,
  add constraint parking_records_location_check check (
    (location_label is null
      and char_length(floor) between 1 and 20
      and char_length(zone) between 1 and 20)
    or (location_label is not null and floor = location_label and zone = '' and spot = ''
      and char_length(location_label) between 1 and 80
      and location_label !~ U&'[\0001-\001f\007f-\009f\2028\2029]'
      and location_label = btrim(location_label,
        U&' \00a0\1680\2000\2001\2002\2003\2004\2005\2006\2007\2008\2009\200a\202f\205f\3000\feff'))
  );

create function public.create_labeled_parking_record(
  p_vehicle_id uuid, p_location_label text, p_idempotency_key uuid
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  u uuid := private.require_user();
  r public.parking_records;
begin
  perform 1 from public.vehicles where id = p_vehicle_id for update;
  if not public.is_vehicle_member(p_vehicle_id) then
    raise exception '차량 구성원만 기록할 수 있습니다.' using errcode = '42501';
  end if;
  if p_location_label is null or p_idempotency_key is null then
    raise exception '주차 위치 입력값을 확인해 주세요.' using errcode = '22023';
  end if;
  select * into r from public.parking_records
    where vehicle_id = p_vehicle_id and created_by = u and idempotency_key = p_idempotency_key;
  if found then
    if r.location_label is distinct from p_location_label then
      raise exception '같은 저장 요청의 내용이 변경되었습니다.' using errcode = '22023';
    end if;
    return to_jsonb(r);
  end if;
  insert into public.parking_records
    (vehicle_id, location_label, floor, zone, created_by, created_at, idempotency_key)
    values (p_vehicle_id, p_location_label, p_location_label, '', u, clock_timestamp(), p_idempotency_key)
    returning * into r;
  update public.vehicles set latest_parking_record_id = r.id where id = p_vehicle_id;
  return to_jsonb(r);
end $$;

revoke all on function public.create_labeled_parking_record(uuid,text,uuid) from public,anon;
grant execute on function public.create_labeled_parking_record(uuid,text,uuid) to authenticated;
