\set ON_ERROR_STOP on
begin;
create or replace function pg_temp.assert_true(value boolean,label text) returns void language plpgsql as $$
begin if value is distinct from true then raise exception 'FAIL: %',label; end if; raise notice 'PASS: %',label; end $$;
insert into auth.users values ('60000000-0000-0000-0000-000000000001');
set role authenticated;
set request.jwt.claim.sub='60000000-0000-0000-0000-000000000001';
select public.create_vehicle_with_membership('옵션 검사','600가1234','차') as vehicle \gset
select set_config('test.options_vehicle', :'vehicle', true);
select pg_temp.assert_true((select allowed_zones=array['A','B','C','D','E','F','가','나','다','라','마','바'] from public.apartments),'New apartment zone defaults');
reset role;
update public.apartments set allowed_floors=array['F5','F4','F3','F2','F1','B1','B2','B3','B4','B5','B6'], allowed_zones=array['A','B','C','D','E'] where owner_id='60000000-0000-0000-0000-000000000001';
insert into public.apartments(owner_id,name,allowed_floors,allowed_zones) values
 ('60000000-0000-0000-0000-000000000001','initial',array['B1','B2','B3','B4'],array['Z']),
 ('60000000-0000-0000-0000-000000000001','custom',array['B6','F9'],array['가','Z']);
set role authenticated;
select public.create_parking_record_and_set_latest(:'vehicle','B6','E','','기존 가족 메모')->>'id' as old_record \gset
reset role;
\ir ../migrations/20261106034310_parking_option_defaults.sql
select pg_temp.assert_true((select allowed_floors=array['F1','F2','F3','F4','F5','B1','B2','B3','B4','B5'] and allowed_zones=array['A','B','C','D','E','F','가','나','다','라','마','바'] from public.apartments where name='옵션 검사'),'Known legacy defaults upgrade');
select pg_temp.assert_true((select allowed_floors=array['F1','F2','F3','F4','F5','B1','B2','B3','B4','B5'] and allowed_zones=array['Z'] from public.apartments where name='initial'),'Initial floors upgrade independently of custom zones');
select pg_temp.assert_true((select allowed_floors=array['B6','F9'] and allowed_zones=array['가','Z'] from public.apartments where name='custom'),'Custom settings survive');
select pg_temp.assert_true((select floor='B6' and note='기존 가족 메모' from public.parking_records where id=:'old_record'),'Old floor and memo survive');
select pg_temp.assert_true((select latest_parking_record_id=:'old_record' from public.vehicles where id=:'vehicle'),'Latest pointer survives');
select pg_temp.assert_true((select count(*)=1 from public.vehicle_members where vehicle_id=:'vehicle'),'Membership survives');
set role authenticated;
select pg_temp.assert_true(public.create_parking_record_and_set_latest(:'vehicle','F5','F')->>'zone'='F','F zone saves');
select pg_temp.assert_true(public.create_parking_record_and_set_latest(:'vehicle','B5','가')->>'zone'='가','가 zone saves');
select pg_temp.assert_true(public.create_parking_record_and_set_latest(:'vehicle','F1','바')->>'zone'='바','바 zone saves');
select pg_temp.assert_true(public.create_parking_record_and_set_latest(:'vehicle','B8','동문')->>'zone'='동문','Off-list labels save');
select pg_temp.assert_true((select not ('동문'=any(allowed_zones)) from public.apartments where name='옵션 검사'),'Recording leaves apartment presets intact');
select pg_temp.assert_true(not has_function_privilege('anon', 'public.create_labeled_parking_record(uuid,text,uuid)', 'EXECUTE'), 'Labeled RPC denies anonymous users');
do $$
declare
  v uuid := current_setting('test.options_vehicle')::uuid;
  k uuid := gen_random_uuid();
  legacy_key uuid := gen_random_uuid();
  saved jsonb;
  invalid text;
begin
  saved := public.create_labeled_parking_record(v,'103동 P-27',k);
  perform pg_temp.assert_true(saved->>'location_label' = '103동 P-27' and saved->>'floor' = saved->>'location_label' and saved->>'zone' = '' and saved->>'spot' = '', 'Labeled location remains readable in legacy floor headline');
  perform pg_temp.assert_true((select latest_parking_record_id = (saved->>'id')::uuid from public.vehicles where id = v), 'Labeled record updates latest');
  perform pg_temp.assert_true(public.create_labeled_parking_record(v,'103동 P-27',k) = saved, 'Identical retry returns same record');
  begin perform public.create_labeled_parking_record(v,'정문 옆',k); raise exception 'Changed label accepted'; exception when invalid_parameter_value then null; end;
  begin perform public.create_parking_record_and_set_latest(v,'F1','B','','',k); raise exception 'Labeled key accepted for structured record'; exception when invalid_parameter_value then null; end;
  perform public.create_parking_record_and_set_latest(v,'F1','B','','',legacy_key);
  begin perform public.create_labeled_parking_record(v,'정문 옆',legacy_key); raise exception 'Structured key accepted for labeled record'; exception when invalid_parameter_value then null; end;
  perform pg_temp.assert_true(public.create_labeled_parking_record(v,'103동 P-27',k) = saved
    and (select latest_parking_record_id <> (saved->>'id')::uuid from public.vehicles where id = v), 'Retry preserves newer location');
  foreach invalid in array array['','  ',E'A\nB',repeat('가',81)] loop
    begin perform public.create_labeled_parking_record(v,invalid,gen_random_uuid()); raise exception 'Invalid label accepted'; exception when check_violation then null; end;
  end loop;
  perform public.create_labeled_parking_record(v,repeat('가',80),gen_random_uuid());
  perform set_config('request.jwt.claim.sub','60000000-0000-0000-0000-000000000002',true);
  begin perform public.create_labeled_parking_record(v,'정문 옆',gen_random_uuid()); raise exception 'Nonmember write accepted'; exception when insufficient_privilege then null; end;
end $$;
reset role;
rollback;
