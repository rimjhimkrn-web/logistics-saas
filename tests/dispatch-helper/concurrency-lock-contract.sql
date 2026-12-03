\set ON_ERROR_STOP on
CREATE EXTENSION IF NOT EXISTS dblink;

DROP TABLE IF EXISTS public.krim_fixture_capacity_resources;
CREATE TABLE public.krim_fixture_capacity_resources (
  id bigint PRIMARY KEY,
  capacity numeric NOT NULL
);
INSERT INTO public.krim_fixture_capacity_resources VALUES (1, 10);

SELECT dblink_connect('krim_lock_a', 'dbname=' || current_database());
SELECT dblink_connect('krim_lock_b', 'dbname=' || current_database());

DO $test$
DECLARE
  v_locked_id bigint;
  v_count integer;
  v_acquired boolean;
  v_unlocked boolean;
BEGIN
  -- Session A locks the candidate resource and holds the transaction open.
  PERFORM dblink_exec('krim_lock_a', 'BEGIN');
  SELECT id INTO v_locked_id
  FROM dblink('krim_lock_a',
    'SELECT id FROM public.krim_fixture_capacity_resources WHERE id=1 FOR UPDATE'
  ) AS locked_resource(id bigint);
  IF v_locked_id IS DISTINCT FROM 1 THEN
    RAISE EXCEPTION 'Session A failed to lock the expected resource';
  END IF;

  -- Session B must skip the row rather than select a resource being claimed.
  SELECT count(*) INTO v_count
  FROM dblink('krim_lock_b',
    'SELECT id FROM public.krim_fixture_capacity_resources WHERE id=1 FOR UPDATE SKIP LOCKED'
  ) AS candidate(id bigint);
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'Competing session selected a resource already locked by session A';
  END IF;
  PERFORM dblink_exec('krim_lock_a', 'ROLLBACK');

  SELECT count(*) INTO v_count
  FROM dblink('krim_lock_b',
    'SELECT id FROM public.krim_fixture_capacity_resources WHERE id=1 FOR UPDATE SKIP LOCKED'
  ) AS candidate(id bigint);
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Resource was not selectable after session A released its lock';
  END IF;

  -- Custody idempotency lock: session B cannot acquire the same key until A commits.
  PERFORM dblink_exec('krim_lock_a', 'BEGIN');
  PERFORM dblink_exec('krim_lock_a',
    'DO $lock$ BEGIN PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(''krim_custody:300:repeat-key'',0)); END $lock$'
  );
  SELECT acquired INTO v_acquired
  FROM dblink('krim_lock_b',
    'SELECT pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended(''krim_custody:300:repeat-key'',0))'
  ) AS lock_probe(acquired boolean);
  IF v_acquired IS DISTINCT FROM false THEN
    RAISE EXCEPTION 'Second session acquired custody idempotency lock while first session held it';
  END IF;
  PERFORM dblink_exec('krim_lock_a', 'COMMIT');

  SELECT acquired INTO v_acquired
  FROM dblink('krim_lock_b',
    'SELECT pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended(''krim_custody:300:repeat-key'',0))'
  ) AS lock_probe(acquired boolean);
  IF v_acquired IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'Custody advisory lock remained unavailable after first transaction committed';
  END IF;
  SELECT unlocked INTO v_unlocked
  FROM dblink('krim_lock_b',
    'SELECT pg_catalog.pg_advisory_unlock(pg_catalog.hashtextextended(''krim_custody:300:repeat-key'',0))'
  ) AS unlock_result(unlocked boolean);
END
$test$;

SELECT dblink_disconnect('krim_lock_a');
SELECT dblink_disconnect('krim_lock_b');
DROP TABLE public.krim_fixture_capacity_resources;
\echo 'PASS: two independent PostgreSQL sessions verified SKIP LOCKED resource exclusion and custody advisory transaction-lock serialization. This is a lock-primitive contract test, not execution of KRIM production RPC bodies or full-schema integration.'
