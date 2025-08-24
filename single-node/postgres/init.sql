-- Allow replication and logical decoding
ALTER SYSTEM SET wal_level = logical;

-- Reload configuration
SELECT pg_reload_conf();

create schema if not exists app;
set search_path = app, public;