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

-- Capacity candidate locking contract: session A owns the resource row;
-- session B's FOR UPDATE ... SKIP LOCKED must not select that same resource.
SELECT dblink_exec('krim_lock_a', 'BEGIN');
SELECT * FROM dblink('krim_lock_a',
  'SELECT id FROM public.krim_fixture_capacity_resources WHERE id=1 FOR UPDATE'
) AS locked_resource(id bigint);

SELECT count(*) AS skipped_locked_rows
FROM dblink('krim_lock_b',
  'SELECT id FROM public.krim_fixture_capacity_resources WHERE id=1 FOR UPDATE SKIP LOCKED'
) AS candidate(id bigint)
\gset
\if :skipped_locked_rows
  \echo 'FAIL: competing session selected a resource already locked by session A'
  \quit 1
\endif
SELECT dblink_exec('krim_lock_a', 'ROLLBACK');

SELECT count(*) AS available_after_release
FROM dblink('krim_lock_b',
  'SELECT id FROM public.krim_fixture_capacity_resources WHERE id=1 FOR UPDATE SKIP LOCKED'
) AS candidate(id bigint)
\gset
\if :available_after_release != 1
  \echo 'FAIL: resource was not selectable after lock release'
  \quit 1
\endif

-- Custody idempotency serialization contract: the same advisory transaction
-- lock key cannot be acquired by a second session until the first commits.
SELECT dblink_exec('krim_lock_a', 'BEGIN');
SELECT dblink_exec('krim_lock_a',
  'DO $lock$ BEGIN PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(''krim_custody:300:repeat-key'',0)); END $lock$'
);
SELECT acquired AS second_session_acquired_while_held
FROM dblink('krim_lock_b',
  'SELECT pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended(''krim_custody:300:repeat-key'',0))'
) AS lock_probe(acquired boolean)
\gset
\if :second_session_acquired_while_held
  \echo 'FAIL: second session acquired custody idempotency lock while first held it'
  \quit 1
\endif
SELECT dblink_exec('krim_lock_a', 'COMMIT');

SELECT acquired AS second_session_acquired_after_release
FROM dblink('krim_lock_b',
  'SELECT pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended(''krim_custody:300:repeat-key'',0))'
) AS lock_probe(acquired boolean)
\gset
\if :second_session_acquired_after_release != t
  \echo 'FAIL: custody advisory lock remained unavailable after first transaction committed'
  \quit 1
\endif
SELECT dblink_exec('krim_lock_b', 'SELECT pg_catalog.pg_advisory_unlock(pg_catalog.hashtextextended(''krim_custody:300:repeat-key'',0))');

SELECT dblink_disconnect('krim_lock_a');
SELECT dblink_disconnect('krim_lock_b');
DROP TABLE public.krim_fixture_capacity_resources;
\echo 'PASS: two independent PostgreSQL sessions verified SKIP LOCKED resource exclusion and custody advisory transaction-lock serialization. This is a lock-primitive contract test, not execution of KRIM production RPC bodies or full-schema integration.'
