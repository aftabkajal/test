-- ============================================================
-- Deprovision Core schema for PostgreSQL/Npgsql
-- Behavior: drops the core schema and everything inside it.
-- WARNING: CASCADE deletes all tables, views, functions, types, and data
--          under schema "core".
-- ============================================================


DROP SCHEMA IF EXISTS core CASCADE;

-- Optional only if you are sure this database does not need uuid-ossp elsewhere:
-- DROP EXTENSION IF EXISTS "uuid-ossp";
