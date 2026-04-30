-- ============================================================
-- Provision Core schema + seed data for PostgreSQL/Npgsql
-- Behavior: if any SQL statement fails, the transaction rolls back.
-- Recommended: execute this as a single script/job.
-- ============================================================


DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'uuid-ossp') THEN
        CREATE EXTENSION "uuid-ossp" WITH SCHEMA public;
    END IF;
END $MIGRATION$;
--
-- PostgreSQL database dump
--

-- Dumped from database version 17.9 (Ubuntu 17.9-1.pgdg24.04+1)
-- Dumped by pg_dump version 17.2

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
-- Removed for backward compatibility: SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: core; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA IF NOT EXISTS core;


--
-- Name: AssetDataPointDataType; Type: TYPE; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace WHERE t.typname = 'AssetDataPointDataType' AND n.nspname = 'core') THEN
    CREATE TYPE core."AssetDataPointDataType" AS ENUM (
        'Boolean',
        'Float',
        'Integer',
        'UInt32'
    );
    END IF;
END $MIGRATION$;


--
-- Name: AssetDataPointType; Type: TYPE; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace WHERE t.typname = 'AssetDataPointType' AND n.nspname = 'core') THEN
    CREATE TYPE core."AssetDataPointType" AS ENUM (
        'Binary',
        'Analog',
        'Digital',
        'Multistate',
        'Accumulator'
    );
    END IF;
END $MIGRATION$;


--
-- Name: AssetStatus; Type: TYPE; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace WHERE t.typname = 'AssetStatus' AND n.nspname = 'core') THEN
    CREATE TYPE core."AssetStatus" AS ENUM (
        'Live',
        'Suspended',
        'Archived',
        'Decommissioned'
    );
    END IF;
END $MIGRATION$;


--
-- Name: Relationship_type; Type: TYPE; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace WHERE t.typname = 'Relationship_type' AND n.nspname = 'core') THEN
    CREATE TYPE core."Relationship_type" AS ENUM (
        'feeds',
        'supplies',
        'serves',
        'controls',
        'regulates',
        'supplyAir',
        'supplyWater',
        'exhausts',
        'discharges',
        'delivers',
        'hasPart',
        'hasZone'
    );
    END IF;
END $MIGRATION$;


--
-- Name: RoleEffect; Type: TYPE; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace WHERE t.typname = 'RoleEffect' AND n.nspname = 'core') THEN
    CREATE TYPE core."RoleEffect" AS ENUM (
        'Allow',
        'Deny'
    );
    END IF;
END $MIGRATION$;


--
-- Name: UserStatus; Type: TYPE; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace WHERE t.typname = 'UserStatus' AND n.nspname = 'core') THEN
    CREATE TYPE core."UserStatus" AS ENUM (
        'Active',
        'Disabled'
    );
    END IF;
END $MIGRATION$;


--
-- Name: after_update_space(); Type: FUNCTION; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE p.proname = 'after_update_space' AND n.nspname = 'core') THEN
    CREATE FUNCTION core.after_update_space() RETURNS trigger
        LANGUAGE plpgsql
        AS $$
            BEGIN
            IF OLD.slug_name <> NEW.slug_name
                THEN
                UPDATE core."Space" SET "updatedAt" = NOW()
                WHERE parent_id = NEW.id;
            END IF;
            RETURN NEW;
            END;
            $$;
    END IF;
END $MIGRATION$;


--
-- Name: asset_classification_family_tree(uuid); Type: FUNCTION; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE p.proname = 'asset_classification_family_tree' AND n.nspname = 'core') THEN
    CREATE FUNCTION core.asset_classification_family_tree(_id uuid) RETURNS TABLE(id uuid, name character varying, parent_id uuid, metadata jsonb, "hasChildren" boolean)
        LANGUAGE plpgsql
        AS $_$
    BEGIN
     RETURN QUERY
     WITH RECURSIVE starting (id, name, metadata, parent_id, "hasChildren") AS
     (
      SELECT t.id, t.name, t.metadata, t.parent_id, exists (select from core."AssetClassification" acc where acc.parent_id = t.id) "hasChildren"
      FROM core."AssetClassification" t
      WHERE t.id = $1
     ),
     descendants (id, name, parent_id,metadata, "hasChildren") AS
     (
      SELECT s.id, s.name, s.metadata, s.parent_id, exists (select from core."AssetClassification" acc where acc.parent_id = s.id) "hasChildren"
      FROM starting s
      UNION ALL
      SELECT t.id, t.name, t.metadata ,t.parent_id, exists (select from core."AssetClassification" acc where acc.parent_id = t.id) "hasChildren"
      FROM core."AssetClassification" t JOIN descendants AS d ON t.parent_id = d.id
     ),
     ancestors (id, name, parent_id, metadata,"hasChildren") AS
     (
      SELECT t1.id, t1.name, t1.metadata ,t1.parent_id, exists (select from core."AssetClassification" acc where acc.parent_id = t1.id) "hasChildren"
      FROM core."AssetClassification" t1
      WHERE t1.id IN (SELECT starting.parent_id FROM starting)
      UNION ALL
      SELECT t2.id, t2.name, t2.metadata, t2.parent_id, exists (select from core."AssetClassification" acc where acc.parent_id = t2.id) "hasChildren"
      FROM core."AssetClassification" t2 JOIN ancestors AS a ON t2.id = a.parent_id
     )
     select rs.id, rs.name,rs.metadata,rs.parent_id, rs."hasChildren" from (
      TABLE ancestors
      UNION ALL
      TABLE descendants
     ) rs;
    END
    $_$;
    END IF;
END $MIGRATION$;


--
-- Name: asset_documentgroup_family_tree(uuid); Type: FUNCTION; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE p.proname = 'asset_documentgroup_family_tree' AND n.nspname = 'core') THEN
    CREATE FUNCTION core.asset_documentgroup_family_tree(_id uuid) RETURNS TABLE(id uuid, name character varying, parent_id uuid, "hasChildren" boolean)
        LANGUAGE plpgsql
        AS $_$
            BEGIN
                RETURN QUERY
                WITH RECURSIVE starting (id, name, parent_id, "hasChildren") AS
                (
                    SELECT t.id, t.name, t.parent_id, exists (select from core."AssetDocumentGroup" acc where acc.parent_id = t.id) "hasChildren"
                    FROM core."AssetDocumentGroup" t
                    WHERE t.id = $1
                ),
                descendants (id, name, parent_id, "hasChildren") AS
                (
                    SELECT s.id, s.name, s.parent_id, exists (select from core."AssetDocumentGroup" acc where acc.parent_id = s.id) "hasChildren"
                    FROM starting s
                    UNION ALL
                    SELECT t.id, t.name, t.parent_id, exists (select from core."AssetDocumentGroup" acc where acc.parent_id = t.id) "hasChildren"
                    FROM core."AssetDocumentGroup" t JOIN descendants AS d ON t.parent_id = d.id
                ),
                ancestors (id, name, parent_id, "hasChildren") AS
                (
                    SELECT t1.id, t1.name, t1.parent_id, exists (select from core."AssetDocumentGroup" acc where acc.parent_id = t1.id) "hasChildren"
                    FROM core."AssetDocumentGroup" t1
                    WHERE t1.id IN (SELECT starting.parent_id FROM starting)
                    UNION ALL
                    SELECT t2.id, t2.name, t2.parent_id, exists (select from core."AssetDocumentGroup" acc where acc.parent_id = t2.id) "hasChildren"
                    FROM core."AssetDocumentGroup" t2 JOIN ancestors AS a ON t2.id = a.parent_id
                )
                select rs.id, rs.name, rs.parent_id, rs."hasChildren" from (
                    TABLE ancestors
                    UNION ALL
                    TABLE descendants
                ) rs;
            END
            $_$;
    END IF;
END $MIGRATION$;


--
-- Name: asset_relationship_family_tree(uuid); Type: FUNCTION; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE p.proname = 'asset_relationship_family_tree' AND n.nspname = 'core') THEN
    CREATE FUNCTION core.asset_relationship_family_tree(_id uuid) RETURNS TABLE(asset_parent_id uuid, asset_child_id uuid, relationship core."Relationship_type")
        LANGUAGE plpgsql
        AS $$
            BEGIN
                RETURN QUERY
                WITH RECURSIVE descendants AS (
                    SELECT ar.asset_parent_id, ar.asset_child_id, ar.relationship
                    FROM core."AssetRelationship" ar
                    WHERE ar.asset_parent_id = _id
                    UNION
                    SELECT ar.asset_parent_id, ar.asset_child_id, ar.relationship
                    FROM core."AssetRelationship" ar
                    INNER JOIN descendants d ON ar.asset_parent_id = d.asset_child_id
                ),
                ancestors AS (
                    SELECT ar.asset_parent_id, ar.asset_child_id, ar.relationship
                    FROM core."AssetRelationship" ar
                    WHERE ar.asset_child_id = _id
                    UNION
                    SELECT ar.asset_parent_id, ar.asset_child_id, ar.relationship
                    FROM core."AssetRelationship" ar
                    INNER JOIN ancestors a ON ar.asset_child_id = a.asset_parent_id
                )
                SELECT * FROM descendants
                UNION
                SELECT * FROM ancestors;
            END;
            $$;
    END IF;
END $MIGRATION$;


--
-- Name: before_insert_update_space(); Type: FUNCTION; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE p.proname = 'before_insert_update_space' AND n.nspname = 'core') THEN
    CREATE FUNCTION core.before_insert_update_space() RETURNS trigger
        LANGUAGE plpgsql
        AS $$
            DECLARE
            parent_slug_name varchar(200);
            BEGIN
            SELECT slug_name INTO parent_slug_name
            FROM core."Space" WHERE id = NEW.parent_id;
    
            IF parent_slug_name <> ''
                THEN NEW.slug_name := CONCAT(parent_slug_name, '/', NEW.space_number);
                ELSE NEW.slug_name := NEW.space_number;
            END IF;
            RETURN NEW;
            END;
            $$;
    END IF;
END $MIGRATION$;


--
-- Name: is_circular_relationship(uuid, uuid, core."Relationship_type"); Type: FUNCTION; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE p.proname = 'is_circular_relationship' AND n.nspname = 'core') THEN
    CREATE FUNCTION core.is_circular_relationship(_asset_parent_id uuid, _asset_child_id uuid, _relationship core."Relationship_type") RETURNS boolean
        LANGUAGE plpgsql
        AS $$
            DECLARE
            exists_cycle boolean;
            BEGIN
            WITH RECURSIVE ancestors AS (
                SELECT asset_parent_id, asset_child_id
                FROM core."AssetRelationship"
                WHERE relationship = _relationship AND asset_child_id = _asset_parent_id
    
                UNION
    
                SELECT ar.asset_parent_id, ar.asset_child_id
                FROM core."AssetRelationship" ar
                JOIN ancestors a ON ar.asset_child_id = a.asset_parent_id
                WHERE ar.relationship = _relationship
            )
    
            SELECT EXISTS (SELECT 1 FROM ancestors WHERE asset_parent_id = _asset_child_id) INTO exists_cycle;
    
            RETURN exists_cycle;
            END;
            $$;
    END IF;
END $MIGRATION$;


--
-- Name: notify_user_updates(); Type: FUNCTION; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE p.proname = 'notify_user_updates' AND n.nspname = 'core') THEN
    CREATE FUNCTION core.notify_user_updates() RETURNS trigger
        LANGUAGE plpgsql
        AS $$
        BEGIN
            PERFORM pg_notify(
            'user_updates',
            json_build_object(
                'operation', TG_OP,
                'user_id', COALESCE(NEW.id, OLD.id),
                'timestamp', NOW(),
                'table', TG_TABLE_NAME,
                'schema', TG_TABLE_SCHEMA
            )::text
            );
            RETURN COALESCE(NEW, OLD);
        END;
        $$;
    END IF;
END $MIGRATION$;


--
-- Name: permission_family_tree(character varying); Type: FUNCTION; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE p.proname = 'permission_family_tree' AND n.nspname = 'core') THEN
    CREATE FUNCTION core.permission_family_tree(_permission_key character varying) RETURNS TABLE(permission_key_parent character varying, permission_key_child character varying, "hasParent" boolean)
        LANGUAGE plpgsql
        AS $_$
            BEGIN
                RETURN QUERY
                WITH RECURSIVE starting AS
                (
                    SELECT pd.*
                    FROM core."PermissionDependency" pd
                    WHERE pd.permission_key_child = $1
                ),
                descendants AS
                (
                    SELECT s.*, exists (select from core."PermissionDependency" pdp where pdp.permission_key_child = s.permission_key_parent) "hasParent"
                    FROM starting s
                    UNION ALL
                    SELECT pd.*, exists (select from core."PermissionDependency" pdp where pdp.permission_key_child = pd.permission_key_parent) "hasParent"
                    FROM core."PermissionDependency" pd JOIN descendants AS d ON pd.permission_key_parent = d.permission_key_child
                ),
                ancestors AS
                (
                    SELECT t1.*, exists (select from core."PermissionDependency" pdp where pdp.permission_key_child = t1.permission_key_parent) "hasParent"
                    FROM core."PermissionDependency" t1
                    WHERE t1.permission_key_child IN (SELECT starting.permission_key_parent FROM starting)
                    UNION ALL
                    SELECT t2.*, exists (select from core."PermissionDependency" pdp where pdp.permission_key_child = t2.permission_key_parent) "hasParent"
                    FROM core."PermissionDependency" t2 JOIN ancestors AS a ON t2.permission_key_child = a.permission_key_parent
                )
                select rs.permission_key_parent, rs.permission_key_child, rs."hasParent" from (
                    TABLE ancestors
                    UNION ALL
                    TABLE descendants
                ) rs;
            END
            $_$;
    END IF;
END $MIGRATION$;


--
-- Name: space_all_children(uuid[]); Type: FUNCTION; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE p.proname = 'space_all_children' AND n.nspname = 'core') THEN
    CREATE FUNCTION core.space_all_children(_ids uuid[]) RETURNS TABLE(id uuid, space_number character varying, parent_id uuid)
        LANGUAGE plpgsql
        AS $$
    BEGIN
        RETURN QUERY
        WITH RECURSIVE descendants AS (
            -- anchor: multiple roots
            SELECT
                s.id,
                s.space_number,
                s.parent_id
            FROM core."Space" s
            WHERE s.id = ANY (_ids)
    
            UNION ALL
    
            -- recursive: children
            SELECT
                c.id,
                c.space_number,
                c.parent_id
            FROM core."Space" c
            JOIN descendants d
                ON c.parent_id = d.id
        )
        SELECT
            d.id,
            d.space_number,
            d.parent_id
        FROM descendants d;
    END;
    $$;
    END IF;
END $MIGRATION$;


--
-- Name: space_all_parents(uuid[]); Type: FUNCTION; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE p.proname = 'space_all_parents' AND n.nspname = 'core') THEN
    CREATE FUNCTION core.space_all_parents(_ids uuid[]) RETURNS TABLE(id uuid, space_number character varying, parent_id uuid)
        LANGUAGE plpgsql
        AS $$
    BEGIN
        RETURN QUERY
        WITH RECURSIVE ancestors AS (
            -- anchor: start from multiple nodes
            SELECT
                s.id,
                s.space_number,
                s.parent_id
            FROM core."Space" s
            WHERE s.id = ANY (_ids)
    
            UNION ALL
    
            -- recursive: walk up to parents
            SELECT
                p.id,
                p.space_number,
                p.parent_id
            FROM core."Space" p
            JOIN ancestors a
                ON p.id = a.parent_id
        )
        SELECT
            a.id,
            a.space_number,
            a.parent_id
        FROM ancestors a;
    END;
    $$;
    END IF;
END $MIGRATION$;


--
-- Name: space_family_tree(uuid); Type: FUNCTION; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE p.proname = 'space_family_tree' AND n.nspname = 'core') THEN
    CREATE FUNCTION core.space_family_tree(_id uuid) RETURNS TABLE(id uuid, space_number character varying, parent_id uuid, count integer, "hasChildren" boolean)
        LANGUAGE plpgsql
        AS $_$
    BEGIN
     RETURN QUERY
     WITH RECURSIVE starting AS
     (
      SELECT l.*
      FROM core."Space" l
      WHERE l.id = $1
     ),
     descendants AS
     (
      SELECT s.*, exists (select from core."Space" lc where lc.parent_id = s.id and lc."deletedAt" isnull) "hasChildren"
      FROM starting s
      UNION ALL
      SELECT t.*, exists (select from core."Space" lc where lc.parent_id = t.id and lc."deletedAt" isnull) "hasChildren"
      FROM core."Space" t JOIN descendants AS d ON t.parent_id = d.id
     ),
     ancestors AS
     (
      SELECT t1.*, exists (select from core."Space" lc where lc.parent_id = t1.id and lc."deletedAt" isnull) "hasChildren"
      FROM core."Space" t1
      WHERE t1.id IN (SELECT starting.parent_id FROM starting)
      UNION ALL
      SELECT t2.*, exists (select from core."Space" lc where lc.parent_id = t2.id and lc."deletedAt" isnull) "hasChildren"
      FROM core."Space" t2 JOIN ancestors AS a ON t2.id = a.parent_id
     )
     SELECT rs.id, rs.space_number, rs.parent_id, rs.count::int, rs."hasChildren" FROM (
      TABLE ancestors
      UNION ALL
      TABLE descendants
     ) rs;
    END
    $_$;
    END IF;
END $MIGRATION$;


--
-- Name: update_space_counts(); Type: FUNCTION; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE p.proname = 'update_space_counts' AND n.nspname = 'core') THEN
    CREATE FUNCTION core.update_space_counts() RETURNS trigger
        LANGUAGE plpgsql
        AS $$
    DECLARE
        affected_ids uuid[];
    BEGIN
        -- Determine which space IDs need their counts updated
        IF TG_OP = 'DELETE' THEN
            -- For DELETE, use OLD.parent_id directly since the row no longer exists after DELETE
            WITH RECURSIVE ancestors AS (
                SELECT OLD.parent_id AS id
                WHERE OLD.parent_id IS NOT NULL
    
                UNION ALL
    
                SELECT s.parent_id AS id
                FROM core."Space" s
                INNER JOIN ancestors a ON s.id = a.id
                WHERE s.parent_id IS NOT NULL
            )
            SELECT array_agg(DISTINCT id) INTO affected_ids FROM ancestors WHERE id IS NOT NULL;
    
        ELSIF TG_OP = 'INSERT' THEN
            -- For INSERT, get all ancestors of the new space
            WITH RECURSIVE ancestors AS (
                SELECT NEW.parent_id AS id
                WHERE NEW.parent_id IS NOT NULL
    
                UNION ALL
    
                SELECT s.parent_id AS id
                FROM core."Space" s
                INNER JOIN ancestors a ON s.id = a.id
                WHERE s.parent_id IS NOT NULL
            )
            SELECT array_agg(DISTINCT id) INTO affected_ids FROM ancestors WHERE id IS NOT NULL;
    
        ELSIF TG_OP = 'UPDATE' THEN
            -- Only react to parent_id or deletedAt changes; count-only updates are ignored to prevent infinite loop
            IF OLD.parent_id IS DISTINCT FROM NEW.parent_id OR OLD."deletedAt" IS DISTINCT FROM NEW."deletedAt" THEN
                WITH RECURSIVE ancestors AS (
                    -- Old parent chain (if parent_id changed)
                    SELECT OLD.parent_id AS id
                    WHERE OLD.parent_id IS NOT NULL AND OLD.parent_id IS DISTINCT FROM NEW.parent_id
    
                    UNION ALL
    
                    -- New parent chain (covers both: new parent when parent changed, or current parent when only deletedAt changed)
                    SELECT NEW.parent_id AS id
                    WHERE NEW.parent_id IS NOT NULL
    
                    UNION ALL
    
                    SELECT s.parent_id AS id
                    FROM core."Space" s
                    INNER JOIN ancestors a ON s.id = a.id
                    WHERE s.parent_id IS NOT NULL
                )
                SELECT array_agg(DISTINCT id) INTO affected_ids FROM ancestors WHERE id IS NOT NULL;
            ELSE
                -- Only count or other non-structural fields changed — nothing to update
                affected_ids := ARRAY[]::uuid[];
            END IF;
        END IF;
    
        -- Update counts for all affected spaces
        IF affected_ids IS NOT NULL AND array_length(affected_ids, 1) > 0 THEN
            UPDATE core."Space" s
            SET count = (
                WITH RECURSIVE children AS (
                    SELECT id
                    FROM core."Space"
                    WHERE parent_id = s.id AND "deletedAt" IS NULL
    
                    UNION ALL
    
                    SELECT sp.id
                    FROM core."Space" sp
                    INNER JOIN children c ON sp.parent_id = c.id
                    WHERE sp."deletedAt" IS NULL
                )
                SELECT COUNT(*) FROM children
            )
            WHERE s.id = ANY(affected_ids);
        END IF;
    
        IF TG_OP = 'DELETE' THEN
            RETURN OLD;
        ELSE
            RETURN NEW;
        END IF;
    END;
    $$;
    END IF;
END $MIGRATION$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: Asset; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."Asset" (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    space_id uuid NOT NULL,
    asset_classification_id uuid NOT NULL,
    name character varying(200) NOT NULL,
    model_number character varying(150),
    serial_number character varying(150),
    installation_date date,
    commissioning_date date,
    warranty_expiry_date date,
    details text,
    change_log json,
    geometry json,
    bim_identifier character varying(150),
    metadata jsonb,
    tags json,
    status core."AssetStatus" DEFAULT 'Live'::core."AssetStatus" NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: AssetClassification; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."AssetClassification" (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    parent_id uuid,
    name character varying(150) NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now(),
    metadata jsonb
);


--
-- Name: AssetDataPoint; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."AssetDataPoint" (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    asset_id uuid NOT NULL,
    asset_datapoint_name_id uuid NOT NULL,
    datapoint_tag character varying(255) NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: AssetDataPointName; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."AssetDataPointName" (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    name character varying(200) NOT NULL,
    datapoint_type core."AssetDataPointType" NOT NULL,
    datapoint_datatype core."AssetDataPointDataType" NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: AssetDocumentFile; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."AssetDocumentFile" (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    asset_document_group_id uuid NOT NULL,
    name character varying(255) NOT NULL,
    url character varying(255) NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: AssetDocumentGroup; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."AssetDocumentGroup" (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    parent_id uuid,
    name character varying(255) NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: AssetDocumentation; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."AssetDocumentation" (
    asset_id uuid NOT NULL,
    asset_document_file_id uuid NOT NULL
);


--
-- Name: AssetRelationship; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."AssetRelationship" (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    asset_parent_id uuid NOT NULL,
    relationship core."Relationship_type" NOT NULL,
    asset_child_id uuid,
    space_id uuid,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: Module; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."Module" (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    module_group_id uuid NOT NULL,
    name character varying(75) NOT NULL,
    module_identifier character varying(75) NOT NULL,
    "isEnabled" boolean DEFAULT true NOT NULL,
    "order" smallint NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: ModuleGroup; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."ModuleGroup" (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    parent_id uuid,
    name character varying(100) NOT NULL,
    "order" smallint NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: Permission; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."Permission" (
    module_id uuid NOT NULL,
    permission_key character varying(200) NOT NULL,
    name character varying(255) NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: PermissionDependency; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."PermissionDependency" (
    permission_key_parent character varying(200) NOT NULL,
    permission_key_child character varying(200) NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: Role; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."Role" (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    name character varying(75) NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: RolePermission; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."RolePermission" (
    role_id uuid NOT NULL,
    permission_key character varying(200) NOT NULL,
    effect core."RoleEffect" NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: Space; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."Space" (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    parent_id uuid,
    space_number character varying(200) NOT NULL,
    space_name character varying(200),
    slug_name character varying(200),
    metadata jsonb,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now(),
    "deletedAt" timestamp without time zone,
    count bigint DEFAULT 0
);


--
-- Name: COLUMN "Space".count; Type: COMMENT; Schema: core; Owner: -
--

COMMENT ON COLUMN core."Space".count IS 'Deep count of all non-deleted descendants (children, grandchildren, etc.), are automatically updated by DB trigger';


--
-- Name: User; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."User" (
    id uuid DEFAULT public.uuid_generate_v4() NOT NULL,
    role_id uuid NOT NULL,
    full_name character varying(100) NOT NULL,
    email_address character varying(150) NOT NULL,
    status core."UserStatus" NOT NULL,
    area_code character varying(3),
    mobile_number character varying(16),
    device_id character varying(255),
    device_fcm_token character varying(255),
    image_url character varying(255),
    last_login_datetime timestamp without time zone,
    datetime_format_preference character varying(25) DEFAULT 'YYYY-MM-DD HH:mm:ss'::character varying,
    date_format_preference character varying(15) DEFAULT 'YYYY-MM-DD'::character varying,
    device_brand character varying(50),
    device_os_version character varying(20),
    app_version_name character varying(20),
    app_version_code smallint,
    metadata jsonb,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now(),
    first_name character varying(100),
    last_name character varying(100)
);

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'User' AND n.nspname = 'core') THEN
    ALTER TABLE ONLY core."User" REPLICA IDENTITY FULL;
    END IF;
END $MIGRATION$;


--
-- Name: UserAccess; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE IF NOT EXISTS core."UserAccess" (
    user_id uuid NOT NULL,
    space_id uuid NOT NULL,
    "createdAt" timestamp without time zone DEFAULT now(),
    "updatedAt" timestamp without time zone DEFAULT now()
);


--
-- Name: AssetClassification AssetClassification_name_key; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetClassification' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetClassification_name_key' AND rel.relname = 'AssetClassification' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetClassification"
        ADD CONSTRAINT "AssetClassification_name_key" UNIQUE (name);
    END IF;
END $MIGRATION$;


--
-- Name: AssetClassification AssetClassification_parent_id_name_key; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetClassification' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetClassification_parent_id_name_key' AND rel.relname = 'AssetClassification' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetClassification"
        ADD CONSTRAINT "AssetClassification_parent_id_name_key" UNIQUE (parent_id, name);
    END IF;
END $MIGRATION$;


--
-- Name: AssetClassification AssetClassification_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetClassification' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetClassification_pkey' AND rel.relname = 'AssetClassification' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetClassification"
        ADD CONSTRAINT "AssetClassification_pkey" PRIMARY KEY (id);
    END IF;
END $MIGRATION$;


--
-- Name: AssetDataPointName AssetDataPointName_name_key; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDataPointName' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetDataPointName_name_key' AND rel.relname = 'AssetDataPointName' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDataPointName"
        ADD CONSTRAINT "AssetDataPointName_name_key" UNIQUE (name);
    END IF;
END $MIGRATION$;


--
-- Name: AssetDataPointName AssetDataPointName_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDataPointName' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetDataPointName_pkey' AND rel.relname = 'AssetDataPointName' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDataPointName"
        ADD CONSTRAINT "AssetDataPointName_pkey" PRIMARY KEY (id);
    END IF;
END $MIGRATION$;


--
-- Name: AssetDataPoint AssetDataPoint_asset_id_datapoint_tag_key; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDataPoint' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetDataPoint_asset_id_datapoint_tag_key' AND rel.relname = 'AssetDataPoint' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDataPoint"
        ADD CONSTRAINT "AssetDataPoint_asset_id_datapoint_tag_key" UNIQUE (asset_id, datapoint_tag);
    END IF;
END $MIGRATION$;


--
-- Name: AssetDataPoint AssetDataPoint_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDataPoint' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetDataPoint_pkey' AND rel.relname = 'AssetDataPoint' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDataPoint"
        ADD CONSTRAINT "AssetDataPoint_pkey" PRIMARY KEY (id);
    END IF;
END $MIGRATION$;


--
-- Name: AssetDocumentFile AssetDocumentFile_asset_document_group_id_name_key; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDocumentFile' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetDocumentFile_asset_document_group_id_name_key' AND rel.relname = 'AssetDocumentFile' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDocumentFile"
        ADD CONSTRAINT "AssetDocumentFile_asset_document_group_id_name_key" UNIQUE (asset_document_group_id, name);
    END IF;
END $MIGRATION$;


--
-- Name: AssetDocumentFile AssetDocumentFile_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDocumentFile' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetDocumentFile_pkey' AND rel.relname = 'AssetDocumentFile' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDocumentFile"
        ADD CONSTRAINT "AssetDocumentFile_pkey" PRIMARY KEY (id);
    END IF;
END $MIGRATION$;


--
-- Name: AssetDocumentGroup AssetDocumentGroup_name_key; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDocumentGroup' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetDocumentGroup_name_key' AND rel.relname = 'AssetDocumentGroup' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDocumentGroup"
        ADD CONSTRAINT "AssetDocumentGroup_name_key" UNIQUE (name);
    END IF;
END $MIGRATION$;


--
-- Name: AssetDocumentGroup AssetDocumentGroup_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDocumentGroup' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetDocumentGroup_pkey' AND rel.relname = 'AssetDocumentGroup' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDocumentGroup"
        ADD CONSTRAINT "AssetDocumentGroup_pkey" PRIMARY KEY (id);
    END IF;
END $MIGRATION$;


--
-- Name: AssetDocumentation AssetDocumentation_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDocumentation' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetDocumentation_pkey' AND rel.relname = 'AssetDocumentation' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDocumentation"
        ADD CONSTRAINT "AssetDocumentation_pkey" PRIMARY KEY (asset_id, asset_document_file_id);
    END IF;
END $MIGRATION$;


--
-- Name: AssetRelationship AssetRelationship_asset_parent_id_asset_child_id_key; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetRelationship' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetRelationship_asset_parent_id_asset_child_id_key' AND rel.relname = 'AssetRelationship' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetRelationship"
        ADD CONSTRAINT "AssetRelationship_asset_parent_id_asset_child_id_key" UNIQUE (asset_parent_id, asset_child_id);
    END IF;
END $MIGRATION$;


--
-- Name: AssetRelationship AssetRelationship_asset_parent_id_space_id_key; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetRelationship' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetRelationship_asset_parent_id_space_id_key' AND rel.relname = 'AssetRelationship' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetRelationship"
        ADD CONSTRAINT "AssetRelationship_asset_parent_id_space_id_key" UNIQUE (asset_parent_id, space_id);
    END IF;
END $MIGRATION$;


--
-- Name: AssetRelationship AssetRelationship_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetRelationship' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'AssetRelationship_pkey' AND rel.relname = 'AssetRelationship' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetRelationship"
        ADD CONSTRAINT "AssetRelationship_pkey" PRIMARY KEY (id);
    END IF;
END $MIGRATION$;


--
-- Name: Asset Asset_name_key; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Asset' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'Asset_name_key' AND rel.relname = 'Asset' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Asset"
        ADD CONSTRAINT "Asset_name_key" UNIQUE (name);
    END IF;
END $MIGRATION$;


--
-- Name: Asset Asset_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Asset' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'Asset_pkey' AND rel.relname = 'Asset' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Asset"
        ADD CONSTRAINT "Asset_pkey" PRIMARY KEY (id);
    END IF;
END $MIGRATION$;


--
-- Name: Asset Asset_serial_number_key; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Asset' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'Asset_serial_number_key' AND rel.relname = 'Asset' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Asset"
        ADD CONSTRAINT "Asset_serial_number_key" UNIQUE (serial_number);
    END IF;
END $MIGRATION$;


--
-- Name: ModuleGroup ModuleGroup_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'ModuleGroup' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'ModuleGroup_pkey' AND rel.relname = 'ModuleGroup' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."ModuleGroup"
        ADD CONSTRAINT "ModuleGroup_pkey" PRIMARY KEY (id);
    END IF;
END $MIGRATION$;


--
-- Name: Module Module_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Module' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'Module_pkey' AND rel.relname = 'Module' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Module"
        ADD CONSTRAINT "Module_pkey" PRIMARY KEY (id);
    END IF;
END $MIGRATION$;


--
-- Name: PermissionDependency PermissionDependency_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'PermissionDependency' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'PermissionDependency_pkey' AND rel.relname = 'PermissionDependency' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."PermissionDependency"
        ADD CONSTRAINT "PermissionDependency_pkey" PRIMARY KEY (permission_key_parent, permission_key_child);
    END IF;
END $MIGRATION$;


--
-- Name: Permission Permission_permission_key_key; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Permission' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'Permission_permission_key_key' AND rel.relname = 'Permission' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Permission"
        ADD CONSTRAINT "Permission_permission_key_key" UNIQUE (permission_key);
    END IF;
END $MIGRATION$;


--
-- Name: Permission Permission_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Permission' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'Permission_pkey' AND rel.relname = 'Permission' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Permission"
        ADD CONSTRAINT "Permission_pkey" PRIMARY KEY (module_id, permission_key);
    END IF;
END $MIGRATION$;


--
-- Name: RolePermission RolePermission_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'RolePermission' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'RolePermission_pkey' AND rel.relname = 'RolePermission' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."RolePermission"
        ADD CONSTRAINT "RolePermission_pkey" PRIMARY KEY (role_id, permission_key);
    END IF;
END $MIGRATION$;


--
-- Name: Role Role_name_key; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Role' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'Role_name_key' AND rel.relname = 'Role' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Role"
        ADD CONSTRAINT "Role_name_key" UNIQUE (name);
    END IF;
END $MIGRATION$;


--
-- Name: Role Role_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Role' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'Role_pkey' AND rel.relname = 'Role' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Role"
        ADD CONSTRAINT "Role_pkey" PRIMARY KEY (id);
    END IF;
END $MIGRATION$;


--
-- Name: Space Space_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Space' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'Space_pkey' AND rel.relname = 'Space' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Space"
        ADD CONSTRAINT "Space_pkey" PRIMARY KEY (id);
    END IF;
END $MIGRATION$;


--
-- Name: UserAccess UserAccess_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'UserAccess' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'UserAccess_pkey' AND rel.relname = 'UserAccess' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."UserAccess"
        ADD CONSTRAINT "UserAccess_pkey" PRIMARY KEY (user_id, space_id);
    END IF;
END $MIGRATION$;


--
-- Name: User User_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'User' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'User_pkey' AND rel.relname = 'User' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."User"
        ADD CONSTRAINT "User_pkey" PRIMARY KEY (id);
    END IF;
END $MIGRATION$;


--
-- Name: Space_parent_id_space_number_idx; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX IF NOT EXISTS "Space_parent_id_space_number_idx" ON core."Space" USING btree (parent_id, space_number);


--
-- Name: Space_space_number_idx; Type: INDEX; Schema: core; Owner: -
--

CREATE UNIQUE INDEX IF NOT EXISTS "Space_space_number_idx" ON core."Space" USING btree (space_number);


--
-- Name: idx_asset_classification_id; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX IF NOT EXISTS idx_asset_classification_id ON core."Asset" USING btree (asset_classification_id);


--
-- Name: idx_asset_datapoint_name_id; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX IF NOT EXISTS idx_asset_datapoint_name_id ON core."AssetDataPoint" USING btree (asset_datapoint_name_id);


--
-- Name: idx_asset_id; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX IF NOT EXISTS idx_asset_id ON core."AssetDataPoint" USING btree (asset_id);


--
-- Name: idx_space_id; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX IF NOT EXISTS idx_space_id ON core."Asset" USING btree (space_id);


--
-- Name: Space tr_au_space; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER tr_au_space AFTER UPDATE ON core."Space" FOR EACH ROW EXECUTE FUNCTION core.after_update_space();


--
-- Name: Space tr_bi_space; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER tr_bi_space BEFORE INSERT ON core."Space" FOR EACH ROW EXECUTE FUNCTION core.before_insert_update_space();


--
-- Name: Space tr_bu_space; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER tr_bu_space BEFORE UPDATE ON core."Space" FOR EACH ROW EXECUTE FUNCTION core.before_insert_update_space();


--
-- Name: Space trigger_update_space_counts; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER trigger_update_space_counts AFTER INSERT OR DELETE OR UPDATE ON core."Space" FOR EACH ROW EXECUTE FUNCTION core.update_space_counts();


--
-- Name: User user_update_notify_trigger; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER user_update_notify_trigger AFTER INSERT OR DELETE OR UPDATE ON core."User" FOR EACH ROW EXECUTE FUNCTION core.notify_user_updates();


--
-- Name: AssetClassification FK_AssetClassification_ParentAssetClassification; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetClassification' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_AssetClassification_ParentAssetClassification' AND rel.relname = 'AssetClassification' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetClassification"
        ADD CONSTRAINT "FK_AssetClassification_ParentAssetClassification" FOREIGN KEY (parent_id) REFERENCES core."AssetClassification"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: AssetDataPoint FK_AssetDataPoint_Asset; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDataPoint' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_AssetDataPoint_Asset' AND rel.relname = 'AssetDataPoint' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDataPoint"
        ADD CONSTRAINT "FK_AssetDataPoint_Asset" FOREIGN KEY (asset_id) REFERENCES core."Asset"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: AssetDataPoint FK_AssetDataPoint_AssetDataPointName; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDataPoint' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_AssetDataPoint_AssetDataPointName' AND rel.relname = 'AssetDataPoint' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDataPoint"
        ADD CONSTRAINT "FK_AssetDataPoint_AssetDataPointName" FOREIGN KEY (asset_datapoint_name_id) REFERENCES core."AssetDataPointName"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: AssetDocumentGroup FK_AssetDocumentGroup_ParentAssetDocumentGroup; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDocumentGroup' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_AssetDocumentGroup_ParentAssetDocumentGroup' AND rel.relname = 'AssetDocumentGroup' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDocumentGroup"
        ADD CONSTRAINT "FK_AssetDocumentGroup_ParentAssetDocumentGroup" FOREIGN KEY (parent_id) REFERENCES core."AssetDocumentGroup"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: AssetDocumentation FK_AssetDocument_Asset; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDocumentation' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_AssetDocument_Asset' AND rel.relname = 'AssetDocumentation' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDocumentation"
        ADD CONSTRAINT "FK_AssetDocument_Asset" FOREIGN KEY (asset_id) REFERENCES core."Asset"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: AssetDocumentFile FK_AssetDocument_AssetDocumentGroup; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDocumentFile' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_AssetDocument_AssetDocumentGroup' AND rel.relname = 'AssetDocumentFile' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDocumentFile"
        ADD CONSTRAINT "FK_AssetDocument_AssetDocumentGroup" FOREIGN KEY (asset_document_group_id) REFERENCES core."AssetDocumentGroup"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: AssetDocumentation FK_AssetDocumentation_AssetDocumentFile; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetDocumentation' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_AssetDocumentation_AssetDocumentFile' AND rel.relname = 'AssetDocumentation' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetDocumentation"
        ADD CONSTRAINT "FK_AssetDocumentation_AssetDocumentFile" FOREIGN KEY (asset_document_file_id) REFERENCES core."AssetDocumentFile"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: AssetRelationship FK_AssetRelationship_AssetChild; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetRelationship' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_AssetRelationship_AssetChild' AND rel.relname = 'AssetRelationship' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetRelationship"
        ADD CONSTRAINT "FK_AssetRelationship_AssetChild" FOREIGN KEY (asset_child_id) REFERENCES core."Asset"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: AssetRelationship FK_AssetRelationship_AssetParent; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetRelationship' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_AssetRelationship_AssetParent' AND rel.relname = 'AssetRelationship' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetRelationship"
        ADD CONSTRAINT "FK_AssetRelationship_AssetParent" FOREIGN KEY (asset_parent_id) REFERENCES core."Asset"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: AssetRelationship FK_AssetRelationship_Space; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'AssetRelationship' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_AssetRelationship_Space' AND rel.relname = 'AssetRelationship' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."AssetRelationship"
        ADD CONSTRAINT "FK_AssetRelationship_Space" FOREIGN KEY (space_id) REFERENCES core."Space"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: Asset FK_Asset_AssetClassification; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Asset' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_Asset_AssetClassification' AND rel.relname = 'Asset' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Asset"
        ADD CONSTRAINT "FK_Asset_AssetClassification" FOREIGN KEY (asset_classification_id) REFERENCES core."AssetClassification"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: Asset FK_Asset_Space; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Asset' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_Asset_Space' AND rel.relname = 'Asset' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Asset"
        ADD CONSTRAINT "FK_Asset_Space" FOREIGN KEY (space_id) REFERENCES core."Space"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: Space FK_Location_LocationParent; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Space' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_Location_LocationParent' AND rel.relname = 'Space' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Space"
        ADD CONSTRAINT "FK_Location_LocationParent" FOREIGN KEY (parent_id) REFERENCES core."Space"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: ModuleGroup FK_ModuleGroup_ModuleGroupParent; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'ModuleGroup' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_ModuleGroup_ModuleGroupParent' AND rel.relname = 'ModuleGroup' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."ModuleGroup"
        ADD CONSTRAINT "FK_ModuleGroup_ModuleGroupParent" FOREIGN KEY (parent_id) REFERENCES core."ModuleGroup"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: Module FK_Module_ModuleGroup; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Module' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_Module_ModuleGroup' AND rel.relname = 'Module' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Module"
        ADD CONSTRAINT "FK_Module_ModuleGroup" FOREIGN KEY (module_group_id) REFERENCES core."ModuleGroup"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: PermissionDependency FK_PermissionDependency_PermissionChild; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'PermissionDependency' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_PermissionDependency_PermissionChild' AND rel.relname = 'PermissionDependency' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."PermissionDependency"
        ADD CONSTRAINT "FK_PermissionDependency_PermissionChild" FOREIGN KEY (permission_key_child) REFERENCES core."Permission"(permission_key) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: PermissionDependency FK_PermissionDependency_PermissionParent; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'PermissionDependency' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_PermissionDependency_PermissionParent' AND rel.relname = 'PermissionDependency' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."PermissionDependency"
        ADD CONSTRAINT "FK_PermissionDependency_PermissionParent" FOREIGN KEY (permission_key_parent) REFERENCES core."Permission"(permission_key) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: Permission FK_Permission_Module; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'Permission' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_Permission_Module' AND rel.relname = 'Permission' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."Permission"
        ADD CONSTRAINT "FK_Permission_Module" FOREIGN KEY (module_id) REFERENCES core."Module"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: RolePermission FK_RolePermission_Permission; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'RolePermission' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_RolePermission_Permission' AND rel.relname = 'RolePermission' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."RolePermission"
        ADD CONSTRAINT "FK_RolePermission_Permission" FOREIGN KEY (permission_key) REFERENCES core."Permission"(permission_key) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: RolePermission FK_RolePermission_Role; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'RolePermission' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_RolePermission_Role' AND rel.relname = 'RolePermission' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."RolePermission"
        ADD CONSTRAINT "FK_RolePermission_Role" FOREIGN KEY (role_id) REFERENCES core."Role"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: UserAccess FK_UserAccess_Space; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'UserAccess' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_UserAccess_Space' AND rel.relname = 'UserAccess' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."UserAccess"
        ADD CONSTRAINT "FK_UserAccess_Space" FOREIGN KEY (space_id) REFERENCES core."Space"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: UserAccess FK_UserAccess_User; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'UserAccess' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_UserAccess_User' AND rel.relname = 'UserAccess' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."UserAccess"
        ADD CONSTRAINT "FK_UserAccess_User" FOREIGN KEY (user_id) REFERENCES core."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;
    END IF;
END $MIGRATION$;


--
-- Name: User FK_User_Role; Type: FK CONSTRAINT; Schema: core; Owner: -
--

DO $MIGRATION$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.relname = 'User' AND n.nspname = 'core') 
    AND NOT EXISTS (SELECT 1 FROM pg_constraint con JOIN pg_class rel ON rel.oid = con.conrelid JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace WHERE con.conname = 'FK_User_Role' AND rel.relname = 'User' AND nsp.nspname = 'core') THEN
    ALTER TABLE ONLY core."User"
        ADD CONSTRAINT "FK_User_Role" FOREIGN KEY (role_id) REFERENCES core."Role"(id) ON UPDATE CASCADE ON DELETE SET NULL;
    END IF;
END $MIGRATION$;


--
-- PostgreSQL database dump complete
--



-- ============================================================
-- Seed data
-- ============================================================

--
-- PostgreSQL database dump
--

-- Dumped from database version 17.9 (Ubuntu 17.9-1.pgdg24.04+1)
-- Dumped by pg_dump version 17.2

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Data for Name: AssetClassification; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
INSERT INTO core."AssetClassification" (id, parent_id, name, "createdAt", "updatedAt", metadata) VALUES
(E'b3badf60-b86f-4186-9723-d0fff258e846', NULL, E'Chiller', E'2024-07-11 15:57:16.162', E'2024-07-17 14:00:33.917', NULL),
(E'd3754691-7b3f-45af-8455-8248de2f92a9', NULL, E'Electrical', E'2025-01-15 13:45:30.197299', E'2025-01-15 13:45:30.197299', NULL),
(E'cd8c2004-b59c-4e7f-80f3-c21751ab4dde', NULL, E'Embodied Carbon (Logical)', E'2025-05-07 07:26:06.001929', E'2025-05-07 07:26:06.001929', NULL),
(E'3eb3923f-7cf7-45d6-821b-0a491ba70944', NULL, E'Energy Emissions', E'2025-05-20 04:19:08.586962', E'2025-05-20 04:19:08.586962', NULL),
(E'61ae091f-9721-4b71-a4e7-7b498c28737c', NULL, E'Gas', E'2025-01-31 08:30:52.931456', E'2025-01-31 08:30:52.931456', NULL),
(E'e4d71420-1361-4353-817e-db32ab5a846b', NULL, E'IAQ', E'2025-02-19 15:48:14.088575', E'2025-02-19 15:48:14.088575', NULL),
(E'78db0051-7da6-4206-a93b-30ec73f5d8c5', NULL, E'Operational Energy (Logical)', E'2025-05-07 07:26:26.515089', E'2025-05-07 07:26:26.515089', NULL),
(E'9564a840-4944-4a8d-b30b-c194ecaf0e76', NULL, E'Printer', E'2025-02-04 10:12:55.937494', E'2025-02-04 10:12:55.937494', NULL),
(E'7a5d300d-8c22-4f1a-843b-e984d304ddbf', NULL, E'Sustainability', E'2025-01-14 18:03:29.527644', E'2025-01-14 18:03:29.527644', NULL),
(E'38025410-6c3f-4b62-b9e4-3f5a80bc9a6d', NULL, E'Waste(Logical)', E'2025-02-10 16:15:20.612815', E'2025-02-10 16:15:20.612815', NULL),
(E'd77cb6ac-b364-46e7-bdde-82011cc68eb7', NULL, E'Water', E'2025-01-15 13:45:30.141577', E'2025-01-15 13:45:30.141577', NULL);


--
-- Data for Name: Space; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
INSERT INTO core."Space" (id, parent_id, space_number, space_name, slug_name, metadata, "createdAt", "updatedAt", "deletedAt", count) VALUES
(E'22e67eb6-d0e3-4786-88a5-c53dc1934000', NULL, E'SACEBD2024', E'ACE BD Ltd.', E'SACEBD2024', E'{}', E'2025-05-07 13:15:57.247323', E'2025-05-07 13:15:57.247323', NULL, E'0'),
(E'eb082e26-492d-45b7-9320-aaa7b5c95d36', NULL, E'S07', E'Site 07', E'S07', NULL, E'2025-05-07 13:15:57.247323', E'2025-05-07 13:15:57.247323', NULL, E'0'),
(E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'22e67eb6-d0e3-4786-88a5-c53dc1934000', E'SACEBD2024-LACEBD2024', E'ACE BD Headquerters', E'SACEBD2024/SACEBD2024-LACEBD2024', E'{"type": "Building"}', E'2025-05-07 16:20:38.029431', E'2025-05-07 16:20:38.029431', NULL, E'0'),
(E'bb8c2961-3a59-46cb-8947-7de646a348ed', E'eb082e26-492d-45b7-9320-aaa7b5c95d36', E'S07-BLD-A', E'Building A', E'S07/S07-BLD-A', E'{"type": "Building"}', E'2025-05-07 16:20:38.397192', E'2025-05-07 16:20:38.397192', NULL, E'0'),
(E'1a444bde-c380-439b-bf81-7f5eca402746', NULL, E'sj_group-SMEC_SDN_0001', E'SMEC', E'sj_group-SMEC_SDN_0001', E'{"type": "Project", "value": {"unit": "SGD", "value": 10000000}, "awards": "None", "altitude": {"unit": "m", "value": "n/a"}, "latitude": {"unit": "°", "value": 1.3521}, "postCode": "n/a", "longitude": {"unit": "°", "value": 103.8198}, "projectNumber": 1, "projectStages": "Schematic Design, Developed Design", "confidentiality": "Sensitive", "projectZoneInSG": "n/a", "ashraeClimateZone": "3C", "totalNoOfBuildings": 1, "buildingServicesEngineer": "Atelier Ten", "servicesProvidedByOrganization": "Environmental design, Energy analysis"}', E'2025-11-07 09:07:56.799342', E'2025-11-07 09:07:56.799342', NULL, E'0'),
(E'1b0e6a45-681b-4b00-8da9-88443897e9d4', E'0cb0da39-cc37-48d3-981b-1be0a9b5871c', E'sj_group-LLI_SIN_0003-2', E'Building 2', E'sj_group-LLI_SIN_0003/sj_group-LLI_SIN_0003-2', E'{"use": {"useType1": {"sector": "Education", "largestArea": "Nursery / pre-school", "conditionedArea": {"unit": "m²", "value": 23000}, "netInternalArea": {"unit": "m²", "value": 24000}, "grossInternalArea": {"unit": "m²", "value": 25000}}, "useType2": {"sector": "n/a", "largestArea": "n/a", "conditionedArea": {"unit": "m²", "value": "n/a"}, "netInternalArea": {"unit": "m²", "value": "n/a"}, "grossInternalArea": {"unit": "m²", "value": "n/a"}}, "useType3": {"sector": "n/a", "largestArea": "n/a", "conditionedArea": {"unit": "m²", "value": "n/a"}, "netInternalArea": {"unit": "m²", "value": "n/a"}, "grossInternalArea": {"unit": "m²", "value": "n/a"}}, "useType4": {"sector": "n/a", "largestArea": "n/a", "conditionedArea": {"unit": "m²", "value": "n/a"}, "netInternalArea": {"unit": "m²", "value": "n/a"}, "grossInternalArea": {"unit": "m²", "value": "n/a"}}, "noOfBuildingUseTypes": 1}, "type": "Building", "system": {"primaryChilledWaterSource": "Water-cooled chiller", "onsiteRenewableEnergySystem": "Solar electric (PV)", "primaryHeatSourceSpaceHeating": "Boiler", "primarySpaceConditioningSystem": "VAV", "primaryHeatSourceDomesticHotWaterHeating": "Boiler"}, "technical": {"formFactor": 3, "applicableEnergyCode": "Energy Conservation Act 2012", "windowToWallAreaRatio": {"unit": "%", "value": 0.5}, "innovativeTechnologies": "Rain water collection", "greenBuildingRatingSystem": "Green Mark", "applicableEmbodiedCarbonCode": "Green Mark Scheme"}, "information": {"conditionedArea": {"unit": "m²", "value": 23000}, "netInternalArea": {"unit": "m²", "value": 24000}, "yearOfCompletion": 2023, "externalRendering": "n/a", "storiesAboveGround": 8, "storiesBelowGround": 0, "heightClassification": "3", "percentageRetainedFromExistingBuilding": 0.88}}', E'2025-11-06 08:22:37.236096', E'2025-11-11 05:09:14.975033', NULL, E'0'),
(E'0cb0da39-cc37-48d3-981b-1be0a9b5871c', NULL, E'sj_group-LLI_SIN_0003', E'Continuing Education and Training (CET) Centre', E'sj_group-LLI_SIN_0003', E'{"type": "Project", "value": {"unit": "SGD", "value": 10000000}, "awards": "None", "altitude": {"unit": "m", "value": "n/a"}, "latitude": {"unit": "°", "value": 1.3521}, "postCode": "n/a", "longitude": {"unit": "°", "value": 103.8198}, "projectNumber": 3, "projectStages": "Schematic Design, Developed Design", "confidentiality": "Sensitive", "projectZoneInSG": "East", "ashraeClimateZone": "1A", "totalNoOfBuildings": 2, "buildingServicesEngineer": "Atelier Ten", "servicesProvidedByOrganization": "Environmental design, Energy analysis"}', E'2025-11-06 08:22:33.333506', E'2025-11-06 08:22:33.333506', NULL, E'0'),
(E'f742d2f9-826e-4125-8803-9a6b92dd171a', NULL, E'sj_group-A10_LON_0005', E'Tower Hamlets Town Hall', E'sj_group-A10_LON_0005', E'{"type": "Project", "value": {"unit": "AUD", "value": 10000000}, "awards": "None", "altitude": {"unit": "m", "value": "n/a"}, "latitude": {"unit": "°", "value": 48.50727}, "postCode": "n/a", "longitude": {"unit": "°", "value": 0.12553}, "projectNumber": 5, "projectStages": "Schematic Design, Developed Design", "confidentiality": "Sensitive", "projectZoneInSG": "n/a", "ashraeClimateZone": "3A", "totalNoOfBuildings": 2, "buildingServicesEngineer": "Atelier Ten", "servicesProvidedByOrganization": "Environmental design, Energy analysis"}', E'2025-11-06 08:20:59.533048', E'2025-11-06 08:20:59.533048', NULL, E'0'),
(E'433ecb7a-6f40-4b4b-98d2-8e25d432b22e', NULL, E'SJC_2021', E'Surbana Jurong Campus', E'SJC_2021', E'{"Type": "Site"}', E'2025-05-07 13:15:57.247323', E'2025-05-07 13:15:57.247323', NULL, E'12'),
(E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'433ecb7a-6f40-4b4b-98d2-8e25d432b22e', E'SJC_2021-LSJC_2021', E'Surbana Jurong Campus', E'SJC_2021/SJC_2021-LSJC_2021', E'{"type": "Building"}', E'2025-05-07 16:20:38.151498', E'2025-05-07 16:20:38.151498', NULL, E'11'),
(E'eb6a9d26-c49b-4fd7-81f5-b4b6f40cfe9f', E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'SACEBD2024-LACEBD2024-30H', E'Mothers Room', E'SACEBD2024/SACEBD2024-LACEBD2024/SACEBD2024-LACEBD2024-30H', E'{"type": "Room"}', E'2025-05-25 14:34:31.708183', E'2025-05-25 15:18:14.4263', NULL, E'0'),
(E'c7ab0787-e3b0-4b83-b41a-459d415f0b37', E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'SACEBD2024-LACEBD2024-30G', E'Prayer Room', E'SACEBD2024/SACEBD2024-LACEBD2024/SACEBD2024-LACEBD2024-30G', E'{"type": "Room"}', E'2025-05-25 14:34:31.708183', E'2025-05-25 15:18:14.4263', NULL, E'0'),
(E'e7ee4213-a5ed-41b6-b8fe-e3208c92c0a9', E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'SACEBD2024-LACEBD2024-30E', E'Pantry1', E'SACEBD2024/SACEBD2024-LACEBD2024/SACEBD2024-LACEBD2024-30E', E'{"type": "Room"}', E'2025-05-25 14:34:31.708183', E'2025-05-25 15:18:14.4263', NULL, E'0'),
(E'71d0702c-fcf6-4d00-ad66-15cb0a0e4ae5', E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'SACEBD2024-LACEBD2024-30F', E'Pantry2', E'SACEBD2024/SACEBD2024-LACEBD2024/SACEBD2024-LACEBD2024-30F', E'{"type": "Room"}', E'2025-05-25 14:34:31.708183', E'2025-05-25 15:18:14.4263', NULL, E'0'),
(E'4a950d57-b55c-4c54-bc2b-e359b449cceb', E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'SACEBD2024-LACEBD2024-30A', E'Pantry', E'SACEBD2024/SACEBD2024-LACEBD2024/SACEBD2024-LACEBD2024-30A', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:18:14.4263', NULL, E'0'),
(E'decbd741-9db0-41a5-857d-67c8031d77fe', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'SJC_2021-LSJC_2021-30E', E'HR/Finance', E'SJC_2021/SJC_2021-LSJC_2021/SJC_2021-LSJC_2021-30E', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:22:04.926618', NULL, E'0'),
(E'593f744d-0fed-4f21-b24f-7a5dcd61372f', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'SJC_2021-LSJC_2021-30C', E'Contact Centre', E'SJC_2021/SJC_2021-LSJC_2021/SJC_2021-LSJC_2021-30C', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:22:04.926618', NULL, E'0'),
(E'4c626287-95c6-43f2-8f2b-3519d2b5d7c0', E'bb8c2961-3a59-46cb-8947-7de646a348ed', E'S07-BLD-A-7C', E'Contact Centre - P1', E'S07/S07-BLD-A/S07-BLD-A-7C', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:23:53.22993', NULL, E'0'),
(E'31113065-56d1-4f49-bd06-146d7dc7c85d', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'SJC_2021-LSJC_2021-30D', E'DSTA', E'SJC_2021/SJC_2021-LSJC_2021/SJC_2021-LSJC_2021-30D', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:22:04.926618', NULL, E'0'),
(E'43f83f03-f534-413a-8ff6-ac917a2b8431', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'SJC_2021-LSJC_2021-30F', E'RECEPTION', E'SJC_2021/SJC_2021-LSJC_2021/SJC_2021-LSJC_2021-30F', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:22:04.926618', NULL, E'0'),
(E'a0efabd4-699b-4a89-9ae4-8373421a40f3', E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'SACEBD2024-LACEBD2024-30B_2', E'General Meeting Room', E'SACEBD2024/SACEBD2024-LACEBD2024/SACEBD2024-LACEBD2024-30B_2', E'{"type": "Room"}', E'2025-05-25 14:34:31.708183', E'2025-05-25 15:18:14.4263', NULL, E'0'),
(E'a329c0d0-ff6a-45f2-ac5c-fe72cff98131', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'SJC_2021-LSJC_2021-30B', E'PANTRY 2', E'SJC_2021/SJC_2021-LSJC_2021/SJC_2021-LSJC_2021-30B', E'{"type": "Room"}', E'2025-05-25 14:34:31.708183', E'2025-05-25 15:22:04.926618', NULL, E'0'),
(E'a7c1fb8a-7105-4e2e-a87f-6ca0b450640b', E'bb8c2961-3a59-46cb-8947-7de646a348ed', E'S07-BLD-A-7E', E'DSTA', E'S07/S07-BLD-A/S07-BLD-A-7E', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:23:53.22993', NULL, E'0'),
(E'b059491b-4b0c-4bdb-9f1d-a6baad85c8a1', E'bb8c2961-3a59-46cb-8947-7de646a348ed', E'S07-BLD-A-7A', E'Outside Library', E'S07/S07-BLD-A/S07-BLD-A-7A', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:23:53.22993', NULL, E'0'),
(E'c3dcc344-bfcc-4fc2-9c6a-b695a8f97702', E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'SACEBD2024-LACEBD2024-30C', E'Executive Meeting Room', E'SACEBD2024/SACEBD2024-LACEBD2024/SACEBD2024-LACEBD2024-30C', E'{"type": "Room"}', E'2025-05-25 14:34:31.708183', E'2025-05-25 15:18:14.4263', NULL, E'0'),
(E'f1711888-83c8-4341-81fb-a8919025da3d', E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'SACEBD2024-LACEBD2024-30D', E'Tea Point', E'SACEBD2024/SACEBD2024-LACEBD2024/SACEBD2024-LACEBD2024-30D', E'{"type": "Room"}', E'2025-05-25 14:34:31.708183', E'2025-05-25 15:18:14.4263', NULL, E'0'),
(E'4e401aeb-db8a-49ff-a4f5-bd1802b01bf3', E'bb8c2961-3a59-46cb-8947-7de646a348ed', E'S07-BLD-A-7B', E'Concierge Area', E'S07/S07-BLD-A/S07-BLD-A-7B', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:23:53.22993', NULL, E'0'),
(E'80d495d2-0f01-4777-b5ae-9dd97fa8d1ea', E'bb8c2961-3a59-46cb-8947-7de646a348ed', E'S07-BLD-A-7D', E'Contact Centre - P3', E'S07/S07-BLD-A/S07-BLD-A-7D', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:23:53.22993', NULL, E'0'),
(E'2637628e-b346-4ea2-a658-d7837ae85565', E'bb8c2961-3a59-46cb-8947-7de646a348ed', E'S07-BLD-A-7F', E'BACK OF HOUSE', E'S07/S07-BLD-A/S07-BLD-A-7F', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:23:53.22993', NULL, E'0'),
(E'af4ce40b-2f7c-4301-aa05-c06b37d3e383', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'SJC_2021-LSJC_2021-30G', E'COLLAB-1', E'SJC_2021/SJC_2021-LSJC_2021/SJC_2021-LSJC_2021-30G', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:22:04.926618', NULL, E'0'),
(E'aa16000f-2d6e-4b1c-b39f-40b625e16aae', E'bb8c2961-3a59-46cb-8947-7de646a348ed', E'S07-BLD-A-7I', E'RECEPTION AREA', E'S07/S07-BLD-A/S07-BLD-A-7I', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:23:53.22993', NULL, E'0'),
(E'96c69d6b-ab30-4921-b6b7-435b7e53444f', E'bb8c2961-3a59-46cb-8947-7de646a348ed', E'S07-BLD-A-7K', E'PANTRY 1', E'S07/S07-BLD-A/S07-BLD-A-7K', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:23:53.22993', NULL, E'0'),
(E'1c3a1b73-b1f2-4c1e-982a-be1610dea645', E'bb8c2961-3a59-46cb-8947-7de646a348ed', E'S07-BLD-A-7J', E'HR/FINANCE', E'S07/S07-BLD-A/S07-BLD-A-7J', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:23:53.22993', NULL, E'0'),
(E'536c72a1-8966-4219-b5d8-f49357680913', E'bb8c2961-3a59-46cb-8947-7de646a348ed', E'S07-BLD-A-7G', E'MEETING BOOTH AREA', E'S07/S07-BLD-A/S07-BLD-A-7G', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:23:53.22993', NULL, E'0'),
(E'65cf9e55-1c67-4abf-b35a-817e2d34901d', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'SJC_2021-LSJC_2021-30I', E'COLLAB-3', E'SJC_2021/SJC_2021-LSJC_2021/SJC_2021-LSJC_2021-30I', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:22:04.926618', NULL, E'0'),
(E'66a1701c-f06d-4082-93df-6f20b5f89029', E'bb8c2961-3a59-46cb-8947-7de646a348ed', E'S07-BLD-A-7H', E'OUTSIDE PANTRY 2', E'S07/S07-BLD-A/S07-BLD-A-7H', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:23:53.22993', NULL, E'0'),
(E'7273f7cf-11e8-47de-bdc9-5f5575f45acc', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'SJC_2021-LSJC_2021-30H', E'COLLAB-2', E'SJC_2021/SJC_2021-LSJC_2021/SJC_2021-LSJC_2021-30H', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:22:04.926618', NULL, E'0'),
(E'b612751b-9b92-4cd8-a21f-abd3fe96631b', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'SJC_2021-LSJC_2021-30A', E'PANTRY 1', E'SJC_2021/SJC_2021-LSJC_2021/SJC_2021-LSJC_2021-30A', E'{"type": "Room"}', E'2025-05-25 14:34:31.708', E'2025-05-25 15:22:04.926', NULL, E'0'),
(E'cfaed33d-608e-4569-828d-ab4117c41975', E'1a444bde-c380-439b-bf81-7f5eca402746', E'sj_group-SMEC_SDN_0001-1', E'SMEC HQ', E'sj_group-SMEC_SDN_0001/sj_group-SMEC_SDN_0001-1', E'{"use": {"useType1": {"sector": "Government + public", "largestArea": "Community centre", "conditionedArea": {"unit": "m²", "value": 9000}, "netInternalArea": {"unit": "m²", "value": 9300}, "grossInternalArea": {"unit": "m²", "value": 9500}}, "useType2": {"sector": "Retail", "largestArea": "Retail", "conditionedArea": {"unit": "m²", "value": 9000}, "netInternalArea": {"unit": "m²", "value": 9300}, "grossInternalArea": {"unit": "m²", "value": 9500}}, "useType3": {"sector": "n/a", "largestArea": "n/a", "conditionedArea": {"unit": "m²", "value": "n/a"}, "netInternalArea": {"unit": "m²", "value": "n/a"}, "grossInternalArea": {"unit": "m²", "value": "n/a"}}, "useType4": {"sector": "n/a", "largestArea": "n/a", "conditionedArea": {"unit": "m²", "value": "n/a"}, "netInternalArea": {"unit": "m²", "value": "n/a"}, "grossInternalArea": {"unit": "m²", "value": "n/a"}}, "noOfBuildingUseTypes": 2}, "type": "Building", "system": {"primaryChilledWaterSource": "Air-cooled chiller", "onsiteRenewableEnergySystem": "Solar electric (PV)", "primaryHeatSourceSpaceHeating": "Heat pump", "primarySpaceConditioningSystem": "DOAS+FCU", "primaryHeatSourceDomesticHotWaterHeating": "Heat pump"}, "technical": {"formFactor": 2.34, "applicableEnergyCode": "Energy Conservation Act 2012", "windowToWallAreaRatio": {"unit": "%", "value": 0.45}, "innovativeTechnologies": "Waste water heat recovery", "greenBuildingRatingSystem": "Fitwel, LEED, LBC, WELL", "applicableEmbodiedCarbonCode": "Green Mark Scheme"}, "information": {"conditionedArea": {"unit": "m²", "value": 18000}, "netInternalArea": {"unit": "m²", "value": 18600}, "yearOfCompletion": 2024, "externalRendering": "n/a", "storiesAboveGround": 21, "storiesBelowGround": 2, "heightClassification": "High rise", "percentageRetainedFromExistingBuilding": 1}}', E'2025-11-07 09:08:01.308308', E'2025-11-11 05:09:29.733785', NULL, E'0'),
(E'871cd968-c21c-47f8-93d7-5aa3ec03a56f', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'SJC_2021-LSJC_2021-30K', E'Electrical Room', E'SJC_2021/SJC_2021-LSJC_2021/SJC_2021-LSJC_2021-30K', E'{"type": "Room"}', E'2025-05-07 16:24:25.510777', E'2025-05-25 15:22:04.926618', NULL, E'0'),
(E'96b9b5dd-2f97-4555-aeac-5fcaa0c29381', E'0cb0da39-cc37-48d3-981b-1be0a9b5871c', E'sj_group-LLI_SIN_0003-1', E'Building 1', E'sj_group-LLI_SIN_0003/sj_group-LLI_SIN_0003-1', E'{"use": {"useType1": {"sector": "Government + public", "largestArea": "Community centre", "conditionedArea": {"unit": "m²", "value": 9000}, "netInternalArea": {"unit": "m²", "value": 9300}, "grossInternalArea": {"unit": "m²", "value": 9500}}, "useType2": {"sector": "Retail", "largestArea": "Retail", "conditionedArea": {"unit": "m²", "value": 9000}, "netInternalArea": {"unit": "m²", "value": 9300}, "grossInternalArea": {"unit": "m²", "value": 9500}}, "useType3": {"sector": "n/a", "largestArea": "n/a", "conditionedArea": {"unit": "m²", "value": "n/a"}, "netInternalArea": {"unit": "m²", "value": "n/a"}, "grossInternalArea": {"unit": "m²", "value": "n/a"}}, "useType4": {"sector": "n/a", "largestArea": "n/a", "conditionedArea": {"unit": "m²", "value": "n/a"}, "netInternalArea": {"unit": "m²", "value": "n/a"}, "grossInternalArea": {"unit": "m²", "value": "n/a"}}, "noOfBuildingUseTypes": 2}, "type": "Building", "system": {"primaryChilledWaterSource": "Air-cooled chiller", "onsiteRenewableEnergySystem": "Solar electric (PV)", "primaryHeatSourceSpaceHeating": "Heat pump", "primarySpaceConditioningSystem": "DOAS+FCU", "primaryHeatSourceDomesticHotWaterHeating": "Heat pump"}, "technical": {"formFactor": 2.34, "applicableEnergyCode": "Energy Conservation Act 2012", "windowToWallAreaRatio": {"unit": "%", "value": 0.45}, "innovativeTechnologies": "Waste water heat recovery", "greenBuildingRatingSystem": "Fitwel, LEED, LBC, WELL", "applicableEmbodiedCarbonCode": "Green Mark Scheme"}, "information": {"conditionedArea": {"unit": "m²", "value": 18000}, "netInternalArea": {"unit": "m²", "value": 18600}, "yearOfCompletion": 2024, "externalRendering": "n/a", "storiesAboveGround": 21, "storiesBelowGround": 2, "heightClassification": "High rise", "percentageRetainedFromExistingBuilding": 1}}', E'2025-11-06 08:22:37.236096', E'2025-11-11 05:09:14.975033', NULL, E'0'),
(E'dad5cdf8-179a-47cd-9d58-cd3fd4373d8d', E'f742d2f9-826e-4125-8803-9a6b92dd171a', E'sj_group-A10_LON_0005-2', E'Hall 2', E'sj_group-A10_LON_0005/sj_group-A10_LON_0005-2', E'{"use": {"useType1": {"sector": "Education", "largestArea": "Nursery / pre-school", "conditionedArea": {"unit": "m²", "value": 1672.254}, "netInternalArea": {"unit": "m²", "value": 1672.254}, "grossInternalArea": {"unit": "m²", "value": 1672.254}}, "useType2": {"sector": "n/a", "largestArea": "n/a", "conditionedArea": {"unit": "m²", "value": "n/a"}, "netInternalArea": {"unit": "m²", "value": "n/a"}, "grossInternalArea": {"unit": "m²", "value": "n/a"}}, "useType3": {"sector": "n/a", "largestArea": "n/a", "conditionedArea": {"unit": "m²", "value": "n/a"}, "netInternalArea": {"unit": "m²", "value": "n/a"}, "grossInternalArea": {"unit": "m²", "value": "n/a"}}, "useType4": {"sector": "n/a", "largestArea": "n/a", "conditionedArea": {"unit": "m²", "value": "n/a"}, "netInternalArea": {"unit": "m²", "value": "n/a"}, "grossInternalArea": {"unit": "m²", "value": "n/a"}}, "noOfBuildingUseTypes": 1}, "type": "Building", "system": {"primaryChilledWaterSource": "Other", "onsiteRenewableEnergySystem": "Solar electric (PV)", "primaryHeatSourceSpaceHeating": "Boiler", "primarySpaceConditioningSystem": "Active chilled beam", "primaryHeatSourceDomesticHotWaterHeating": "Direct electric"}, "technical": {"formFactor": "n/a", "applicableEnergyCode": "n/a", "windowToWallAreaRatio": {"unit": "%", "value": "n/a"}, "innovativeTechnologies": "n/a", "greenBuildingRatingSystem": "n/a", "applicableEmbodiedCarbonCode": "n/a"}, "information": {"conditionedArea": {"unit": "m²", "value": 1672.254}, "netInternalArea": {"unit": "m²", "value": 1718.7055}, "yearOfCompletion": 2025, "externalRendering": "n/a", "storiesAboveGround": 10, "storiesBelowGround": 3, "heightClassification": "High rise", "percentageRetainedFromExistingBuilding": 0.54}}', E'2025-11-06 08:21:02.733845', E'2026-03-20 09:21:10.783573', NULL, E'0'),
(E'd799aaff-7671-493f-8c85-57a096a8b3fb', E'f742d2f9-826e-4125-8803-9a6b92dd171a', E'sj_group-A10_LON_0005-1', E'Hall 1', E'sj_group-A10_LON_0005/sj_group-A10_LON_0005-1', E'{"use": {"useType1": {"sector": "Commercial", "largestArea": "Cinema / movie theater", "conditionedArea": {"unit": "m²", "value": 350}, "netInternalArea": {"unit": "m²", "value": 400}, "grossInternalArea": {"unit": "m²", "value": 500}}, "useType2": {"sector": "Hospitality + sports", "largestArea": "Restaurant", "conditionedArea": {"unit": "m²", "value": 350}, "netInternalArea": {"unit": "m²", "value": 400}, "grossInternalArea": {"unit": "m²", "value": 500}}, "useType3": {"sector": "n/a", "largestArea": "n/a", "conditionedArea": {"unit": "m²", "value": "n/a"}, "netInternalArea": {"unit": "m²", "value": "n/a"}, "grossInternalArea": {"unit": "m²", "value": "n/a"}}, "useType4": {"sector": "n/a", "largestArea": "n/a", "conditionedArea": {"unit": "m²", "value": "n/a"}, "netInternalArea": {"unit": "m²", "value": "n/a"}, "grossInternalArea": {"unit": "m²", "value": "n/a"}}, "noOfBuildingUseTypes": 2}, "type": "Building", "system": {"primaryChilledWaterSource": "Air-cooled chiller", "onsiteRenewableEnergySystem": "Solar electric (PV)", "primaryHeatSourceSpaceHeating": "Heat pump", "primarySpaceConditioningSystem": "DOAS+FCU", "primaryHeatSourceDomesticHotWaterHeating": "Heat pump"}, "technical": {"formFactor": 2.34, "applicableEnergyCode": "AUS Part L2 2021", "windowToWallAreaRatio": {"unit": "%", "value": 45}, "innovativeTechnologies": "Waste water heat recovery", "greenBuildingRatingSystem": "Fitwel, LEED, LBC, WELL", "applicableEmbodiedCarbonCode": "RICS PS v2 (2023)"}, "information": {"conditionedArea": {"unit": "m²", "value": 700}, "netInternalArea": {"unit": "m²", "value": 800}, "yearOfCompletion": 2025, "externalRendering": "n/a", "storiesAboveGround": 5, "storiesBelowGround": 2, "heightClassification": "High rise", "percentageRetainedFromExistingBuilding": 1}}', E'2025-11-06 08:21:02.733845', E'2026-04-10 08:51:26.475154', NULL, E'0'),
(E'438b095a-a95b-418d-acb9-b59f51250e62', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'SJC_2021-LSJC_2021-30L', E'SERVER ROOM', E'SJC_2021/SJC_2021-LSJC_2021/SJC_2021-LSJC_2021-30L', E'{"type": "Room"}', E'2026-04-10 09:15:37.771', E'2026-04-10 09:15:37.771', NULL, E'0');


--
-- Data for Name: Asset; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
INSERT INTO core."Asset" (id, space_id, asset_classification_id, name, model_number, serial_number, installation_date, commissioning_date, warranty_expiry_date, details, change_log, geometry, bim_identifier, metadata, tags, status, "createdAt", "updatedAt") VALUES
(E'3d7689a7-57c9-4630-8bf2-a2d9f1f87845', E'f742d2f9-826e-4125-8803-9a6b92dd171a', E'3eb3923f-7cf7-45d6-821b-0a491ba70944', E'sj_group-A10_LON_0005', NULL, NULL, NULL, NULL, NULL, NULL, E'[{"user":"Thong Huynh","timestamp":"2025-11-06T08:20:59.709Z","data":{"space_id":"f742d2f9-826e-4125-8803-9a6b92dd171a","asset_classification_id":"3eb3923f-7cf7-45d6-821b-0a491ba70944","name":"sj_group-A10_LON_0005","serial_number":null,"model_number":null,"installation_date":null,"commissioning_date":null,"warranty_expiry_date":null,"details":null,"bim_identifier":null,"metadata":null,"tags":null,"geometry":null,"status":"Live","asset_data_points":null,"asset_document_file_id":null,"asset_document_group_id":null}}]', NULL, NULL, NULL, NULL, E'Live', E'2025-11-06 08:21:00.365726', E'2025-11-06 08:21:00.365726'),
(E'0c9c7b30-3fe8-47e8-9a72-e91777f6753b', E'0cb0da39-cc37-48d3-981b-1be0a9b5871c', E'3eb3923f-7cf7-45d6-821b-0a491ba70944', E'sj_group-LLI_SIN_0003', NULL, NULL, NULL, NULL, NULL, NULL, E'[{"user":"Thong Huynh","timestamp":"2025-11-06T08:22:33.130Z","data":{"space_id":"0cb0da39-cc37-48d3-981b-1be0a9b5871c","asset_classification_id":"3eb3923f-7cf7-45d6-821b-0a491ba70944","name":"sj_group-LLI_SIN_0003","serial_number":null,"model_number":null,"installation_date":null,"commissioning_date":null,"warranty_expiry_date":null,"details":null,"bim_identifier":null,"metadata":null,"tags":null,"geometry":null,"status":"Live","asset_data_points":null,"asset_document_file_id":null,"asset_document_group_id":null}}]', NULL, NULL, NULL, NULL, E'Live', E'2025-11-06 08:22:33.787881', E'2025-11-06 08:22:33.787881'),
(E'7d417390-ac05-4cb0-b471-69ebb9b532ec', E'1a444bde-c380-439b-bf81-7f5eca402746', E'3eb3923f-7cf7-45d6-821b-0a491ba70944', E'sj_group-SMEC_SDN_0001', NULL, NULL, NULL, NULL, NULL, NULL, E'[{"user":"Thong Huynh","timestamp":"2025-11-07T09:07:59.271Z","data":{"space_id":"1a444bde-c380-439b-bf81-7f5eca402746","asset_classification_id":"3eb3923f-7cf7-45d6-821b-0a491ba70944","name":"sj_group-SMEC_SDN_0001","serial_number":null,"model_number":null,"installation_date":null,"commissioning_date":null,"warranty_expiry_date":null,"details":null,"bim_identifier":null,"metadata":null,"tags":null,"geometry":null,"status":"Live","asset_data_points":null,"asset_document_file_id":null,"asset_document_group_id":null}}]', NULL, NULL, NULL, NULL, E'Live', E'2025-11-07 09:07:58.792537', E'2025-11-07 09:07:58.792537'),
(E'7fc47b51-50ab-427e-bac6-a9fc160f07cc', E'66a1701c-f06d-4082-93df-6f20b5f89029', E'e4d71420-1361-4353-817e-db32ab5a846b', E'S07/BLD-A/7H', NULL, E'S07BLDAS09', E'2024-10-15', NULL, E'2024-12-15', E'OUTSIDE PANTRY 2 Asset', NULL, NULL, NULL, NULL, NULL, E'Live', E'2025-02-19 16:21:02.291408', E'2025-02-19 16:21:02.291408'),
(E'0df7e504-e7ac-471c-9e96-a2e1a7f1059e', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437', E'2025-01-15 14:24:51.437'),
(E'ded11b28-a0ab-4e39-b1d0-d47dab30c0b3', E'43f83f03-f534-413a-8ff6-ac917a2b8431', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30F/ES/EM04-L', NULL, E'R8V4', E'2024-07-15', NULL, E'2024-07-25', E'EM04-L', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'b407c84a-c240-4ea8-bb5d-bef96e1c8f85', E'43f83f03-f534-413a-8ff6-ac917a2b8431', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30F/ES/EM04-P', NULL, E'P1P6', E'2024-07-15', NULL, E'2024-07-25', E'EM04-P', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'bd3831c1-1c03-4dc1-91be-c65d4c9e23f5', E'31113065-56d1-4f49-bd06-146d7dc7c85d', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30D/ES/EM07-L', NULL, E'9ECR', E'2024-07-15', NULL, E'2024-07-25', E'EM07-L', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'07e5957c-47e0-438a-a484-a2f585c2ed9e', E'eb6a9d26-c49b-4fd7-81f5-b4b6f40cfe9f', E'd77cb6ac-b364-46e7-bdde-82011cc68eb7', E'SACEBD2024/LACEBD2024/30H/WS/05', NULL, E'707', E'2024-07-15', NULL, E'2024-07-25', E'Mothers Room', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:06:38.260742', E'2025-01-15 14:06:38.260742'),
(E'156fbdc8-167b-4805-923c-593c918b393d', E'4a950d57-b55c-4c54-bc2b-e359b449cceb', E'b3badf60-b86f-4186-9723-d0fff258e846', E'SACEBD2024/LACEBD2024/30A/CH/01', NULL, E'SNWEQE23WX', E'2024-07-15', NULL, E'2024-07-25', E'chiller 1', E'[{"user":"Thong Huynh","timestamp":"2024-09-17T09:58:37.661Z","data":{"location_id":"a88d4132-5884-40c1-8349-2918e07bb589","asset_classification_id":"b3badf60-b86f-4186-9723-d0fff258e846","equipment_no":"string 113","serial_number":"string","quantity":1,"installation_date":"2024-07-11","warranty_expire_date":"2024-07-21","details":"string","bim_identifier":"string","asset_documents":[]}}]', NULL, NULL, NULL, NULL, E'Live', E'2024-11-24 12:38:44.116', E'2024-11-24 12:38:44.116'),
(E'33d25938-aaa6-4096-a9e6-2b7b55e45f50', E'1c3a1b73-b1f2-4c1e-982a-be1610dea645', E'e4d71420-1361-4353-817e-db32ab5a846b', E'S07/BLD-A/7J', NULL, E'S07BLDAS11', E'2024-10-15', NULL, E'2024-12-15', E'HR/FINANCE Asset', NULL, NULL, NULL, NULL, NULL, E'Live', E'2025-02-19 16:21:02.410883', E'2025-02-19 16:21:02.410883'),
(E'83a56424-f256-4df3-8093-59059ecd3d7f', E'4e401aeb-db8a-49ff-a4f5-bd1802b01bf3', E'e4d71420-1361-4353-817e-db32ab5a846b', E'S07/BLD-A/7B', NULL, E'S07BLDAS03', E'2024-10-15', NULL, E'2024-12-15', E'Concierge Area Asset', NULL, NULL, NULL, NULL, NULL, E'Live', E'2025-02-19 16:21:01.933437', E'2025-02-19 16:21:01.933437'),
(E'936872da-0933-41ad-93ea-2cac3f15e1a4', E'96c69d6b-ab30-4921-b6b7-435b7e53444f', E'e4d71420-1361-4353-817e-db32ab5a846b', E'S07/BLD-A/7K', NULL, E'S07BLDAS12', E'2024-10-15', NULL, E'2024-12-15', E'PANTRY 1 Asset', NULL, NULL, NULL, NULL, NULL, E'Live', E'2025-02-19 16:21:02.470146', E'2025-02-19 16:21:02.470146'),
(E'9708fb93-9ddc-4360-9d2d-27e8e9b10eec', E'aa16000f-2d6e-4b1c-b39f-40b625e16aae', E'e4d71420-1361-4353-817e-db32ab5a846b', E'S07/BLD-A/7I', NULL, E'S07BLDAS10', E'2024-10-15', NULL, E'2024-12-15', E'RECEPTION AREA Asset', NULL, NULL, NULL, NULL, NULL, E'Live', E'2025-02-19 16:21:02.351385', E'2025-02-19 16:21:02.351385'),
(E'a19f634a-209d-4c0f-b268-abceb8d06181', E'a7c1fb8a-7105-4e2e-a87f-6ca0b450640b', E'e4d71420-1361-4353-817e-db32ab5a846b', E'S07/BLD-A/7E', NULL, E'S07BLDAS06', E'2024-10-15', NULL, E'2024-12-15', E'DSTA Asset', NULL, NULL, NULL, NULL, NULL, E'Live', E'2025-02-19 16:21:02.111821', E'2025-02-19 16:21:02.111821'),
(E'aa7c6466-d21d-487d-9733-27bb5ac4cb85', E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'd77cb6ac-b364-46e7-bdde-82011cc68eb7', E'SACEBD2024/LACEBD2024/WM/01', NULL, E'XXIT0', E'2024-07-15', NULL, E'2024-07-25', E'ACE BD Headquerters', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:06:38.260742', E'2025-01-15 14:06:38.260742'),
(E'ab335ab2-94bd-4ed1-9a9a-b8343b86a7d7', E'e7ee4213-a5ed-41b6-b8fe-e3208c92c0a9', E'd77cb6ac-b364-46e7-bdde-82011cc68eb7', E'SACEBD2024/LACEBD2024/30E/WS/02', NULL, E'0QX', E'2024-07-15', NULL, E'2024-07-25', E'Pantry1', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:06:38.260742', E'2025-01-15 14:06:38.260742'),
(E'ad744d10-487d-4806-9a64-cf90b55c645d', E'4c626287-95c6-43f2-8f2b-3519d2b5d7c0', E'e4d71420-1361-4353-817e-db32ab5a846b', E'S07/BLD-A/7C', NULL, E'S07BLDAS04', E'2024-10-15', NULL, E'2024-12-15', E'Contact Centre - P1 Asset', NULL, NULL, NULL, NULL, NULL, E'Live', E'2025-02-19 16:21:01.992786', E'2025-02-19 16:21:01.992786'),
(E'ae4635f4-04cf-49db-98d4-7341fd9d9226', E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'9564a840-4944-4a8d-b30b-c194ecaf0e76', E'SACEBD2024/LACEBD2024/PM/01', NULL, E'PRINT01', E'2024-10-15', NULL, E'2024-12-15', E'ACE BD Headquarters', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-02-10 07:30:01.414761', E'2025-02-10 07:30:01.414761'),
(E'b27ee883-4491-4978-8783-6076be8ee1aa', E'b059491b-4b0c-4bdb-9f1d-a6baad85c8a1', E'e4d71420-1361-4353-817e-db32ab5a846b', E'S07/BLD-A/7A', NULL, E'S07BLDAS02', E'2024-10-15', NULL, E'2024-12-15', E'Outside Library Asset', NULL, NULL, NULL, NULL, NULL, E'Live', E'2025-02-19 16:21:01.873717', E'2025-02-19 16:21:01.873717'),
(E'bd7e9d5c-7f14-4666-99e0-4bbc4aecb14d', E'a0efabd4-699b-4a89-9ae4-8373421a40f3', E'b3badf60-b86f-4186-9723-d0fff258e846', E'SACEBD2024/LACEBD2024/30B/CH/02', NULL, E'SNWEQE13WY', E'2024-07-15', NULL, E'2024-07-25', E'chiller 2', E'[{"user":"Thong Huynh","timestamp":"2024-09-17T09:58:37.661Z","data":{"location_id":"a88d4132-5884-40c1-8349-2918e07bb589","asset_classification_id":"b3badf60-b86f-4186-9723-d0fff258e846","equipment_no":"string 113","serial_number":"string","quantity":1,"installation_date":"2024-07-11","warranty_expire_date":"2024-07-21","details":"string","bim_identifier":"string","asset_documents":[]}}]', NULL, NULL, NULL, NULL, E'Live', E'2024-11-24 12:41:58.368', E'2024-11-24 12:41:58.368'),
(E'c06479e4-0c62-40dd-a159-58c9479b6a67', E'c7ab0787-e3b0-4b83-b41a-459d415f0b37', E'd77cb6ac-b364-46e7-bdde-82011cc68eb7', E'SACEBD2024/LACEBD2024/30G/WS/04', NULL, E'DI2', E'2024-07-15', NULL, E'2024-07-25', E'Prayer Room', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:06:38.260742', E'2025-01-15 14:06:38.260742'),
(E'c418dece-ef3a-4b6a-9de8-078241e6a838', E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'61ae091f-9721-4b71-a4e7-7b498c28737c', E'SACEBD2024/LACEBD2024/GM/01', NULL, E'ABC01', E'2025-01-01', NULL, E'2025-01-10', E'ACE BD Headquarters', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-31 08:47:32.561525', E'2025-01-31 08:47:32.561525'),
(E'f2eba845-e53e-49f3-a205-3f33fa8bc05c', E'a6207b4b-994c-49d4-8c79-d3b237eb8b81', E'38025410-6c3f-4b62-b9e4-3f5a80bc9a6d', E'SACEBD2024/LACEBD2024/WST/01', NULL, E'WST01', E'2024-10-15', NULL, E'2024-12-15', E'Waste Logical Asset 01', E'{"details": "restored"}', NULL, NULL, NULL, NULL, E'Live', E'2025-02-10 16:19:17.431824', E'2025-02-10 16:19:17.431824'),
(E'fe82c59d-1c03-4728-8314-9c9aa939e845', E'593f744d-0fed-4f21-b24f-7a5dcd61372f', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30C/ES/EM02-L', NULL, E'TFN5', E'2024-07-15', NULL, E'2024-07-25', E'EM02-L', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'385f8c5f-136a-4c17-88d1-8db3eff17e79', E'b7913980-19c6-4922-ac2e-df1565fa9ab4', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/EM/01', NULL, E'A2QIHKL6UKHSP8Z', E'2024-07-15', NULL, E'2024-07-25', NULL, E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'434207e9-9bfd-4da9-bf95-aa101d7b02d1', E'c3dcc344-bfcc-4fc2-9c6a-b695a8f97702', E'b3badf60-b86f-4186-9723-d0fff258e846', E'SACEBD2024/LACEBD2024/30C/CH/03', NULL, E'SNWEQEQW1', E'2024-07-15', NULL, E'2024-07-25', E'chiller 3', E'[{"user":"Thong Huynh","timestamp":"2024-09-17T09:58:37.661Z","data":{"location_id":"a88d4132-5884-40c1-8349-2918e07bb589","asset_classification_id":"b3badf60-b86f-4186-9723-d0fff258e846","equipment_no":"string 113","serial_number":"string","quantity":1,"installation_date":"2024-07-11","warranty_expire_date":"2024-07-21","details":"string","bim_identifier":"string","asset_documents":[]}}]', NULL, NULL, NULL, NULL, E'Live', E'2024-11-24 12:41:58.421', E'2024-11-24 12:41:58.421'),
(E'60a53800-b6d7-4ba2-b885-2444fb88c2f1', E'80d495d2-0f01-4777-b5ae-9dd97fa8d1ea', E'e4d71420-1361-4353-817e-db32ab5a846b', E'S07/BLD-A/7D', NULL, E'S07BLDAS05', E'2024-10-15', NULL, E'2024-12-15', E'Contact Centre - P3 Asset', NULL, NULL, NULL, NULL, NULL, E'Live', E'2025-02-19 16:21:02.052284', E'2025-02-19 16:21:02.052284'),
(E'67a431c5-6123-4443-bb9c-89678f5020d8', E'71d0702c-fcf6-4d00-ad66-15cb0a0e4ae5', E'd77cb6ac-b364-46e7-bdde-82011cc68eb7', E'SACEBD2024/LACEBD2024/30F/WS/03', NULL, E'N1M', E'2024-07-15', NULL, E'2024-07-25', E'Pantry2', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:06:38.260742', E'2025-01-15 14:06:38.260742'),
(E'6b9dfd7c-9de0-4d93-8d75-5aeea788684d', E'f1711888-83c8-4341-81fb-a8919025da3d', E'd77cb6ac-b364-46e7-bdde-82011cc68eb7', E'SACEBD2024/LACEBD2024/30D/WS/01', NULL, E'3E1', E'2024-07-15', NULL, E'2024-07-25', E'Tea Point', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:06:38.260742', E'2025-01-15 14:06:38.260742'),
(E'7468fb76-4d20-49b5-99d5-497358412dc9', E'2637628e-b346-4ea2-a658-d7837ae85565', E'e4d71420-1361-4353-817e-db32ab5a846b', E'S07/BLD-A/7F', NULL, E'S07BLDAS07', E'2024-10-15', NULL, E'2024-12-15', E'BACK OF HOUSE Asset', NULL, NULL, NULL, NULL, NULL, E'Live', E'2025-02-19 16:21:02.171628', E'2025-02-19 16:21:02.171628'),
(E'756a8662-bcb3-4b83-af54-a2d9d05ab832', E'536c72a1-8966-4219-b5d8-f49357680913', E'e4d71420-1361-4353-817e-db32ab5a846b', E'S07/BLD-A/7G', NULL, E'S07BLDAS08', E'2024-10-15', NULL, E'2024-12-15', E'MEETING BOOTH AREA Asset', NULL, NULL, NULL, NULL, NULL, E'Live', E'2025-02-19 16:21:02.231554', E'2025-02-19 16:21:02.231554'),
(E'15720ede-502b-4a4f-a8b5-a8da7607985f', E'b612751b-9b92-4cd8-a21f-abd3fe96631b', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30A/ES/EM09', NULL, E'5543', E'2024-07-15', NULL, E'2024-07-25', E'EM09 (DB-PAN_1_Main)', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437', E'2025-01-15 14:24:51.437'),
(E'83e3a6fc-5dee-4f39-ab18-36fe0fb4b913', E'a329c0d0-ff6a-45f2-ac5c-fe72cff98131', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30B/ES/EM10', NULL, E'A686', E'2024-07-15', NULL, E'2024-07-25', E'EM10 (DB-PAN_2_Main)', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'2be831af-d93d-4b60-bdc5-349007e57d47', E'593f744d-0fed-4f21-b24f-7a5dcd61372f', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30C/ES/EM02', NULL, E'2731', E'2024-07-15', NULL, E'2024-07-25', E'EM02 (DB-CC_Main)', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'23dda9fd-eaae-4aa8-b29c-350a4c6a2c0c', E'31113065-56d1-4f49-bd06-146d7dc7c85d', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30D/ES/EM07', NULL, E'7588', E'2024-07-15', NULL, E'2024-07-25', E'EM07 (DB-DSTA_Main)', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'8fea35b6-1a97-4fbc-bb05-95cf4323a6cd', E'decbd741-9db0-41a5-857d-67c8031d77fe', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30E/ES/EM08', NULL, E'28J2', E'2024-07-15', NULL, E'2024-07-25', E'EM08 (DB-HR_Main)', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'559d71d3-9ce8-488b-a19c-7ec4ba0498f5', E'43f83f03-f534-413a-8ff6-ac917a2b8431', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30F/ES/EM04', NULL, E'4MFV', E'2024-07-15', NULL, E'2024-07-25', E'EM04 (DB-RECEPTION_Main)', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'4cf5ffa9-81a3-4b8e-aae7-cf48d3e98283', E'af4ce40b-2f7c-4301-aa05-c06b37d3e383', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30G/ES/EM03', NULL, E'JE61', E'2024-07-15', NULL, E'2024-07-25', E'EM03 (DB-COLLAB-1_Main)', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'fd0477d2-4e05-44d3-9b5f-42eaad5b6e4a', E'7273f7cf-11e8-47de-bdc9-5f5575f45acc', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30H/ES/EM06', NULL, E'FRD4', E'2024-07-15', NULL, E'2024-07-25', E'EM06 (DB-COLLAB-2_Main)', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'761847d5-4537-4dc3-9c77-5ca0c4e45ea6', E'65cf9e55-1c67-4abf-b35a-817e2d34901d', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30I/ES/EM05', NULL, E'4M8X', E'2024-07-15', NULL, E'2024-07-25', E'EM05 (DB-COLLAB-3_Main)', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'07004de5-ae0f-4d89-b068-ec1cd423751f', E'871cd968-c21c-47f8-93d7-5aa3ec03a56f', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30K/ES/EM-MSB', NULL, E'P0D9', E'2024-07-15', NULL, E'2024-07-25', E'EM-MSB (MSB-CW)', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'53ffb938-84cd-434c-8e0b-7176753cbfb7', E'a329c0d0-ff6a-45f2-ac5c-fe72cff98131', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30B/ES/EM10-L', NULL, E'2D4H', E'2024-07-15', NULL, E'2024-07-25', E'EM10-L', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'0c784a8a-b3b2-480e-b349-de11afdefd56', E'a329c0d0-ff6a-45f2-ac5c-fe72cff98131', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30B/ES/EM10-P', NULL, E'C444', E'2024-07-15', NULL, E'2024-07-25', E'EM10-P', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'ec69df18-e239-4e17-a3af-ce24ae89030a', E'593f744d-0fed-4f21-b24f-7a5dcd61372f', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30C/ES/EM02-P', NULL, E'1Q8W', E'2024-07-15', NULL, E'2024-07-25', E'EM02-P', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'b231a71d-8d96-4c87-b4d7-766017eb0839', E'31113065-56d1-4f49-bd06-146d7dc7c85d', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30D/ES/EM07-P', NULL, E'9MOL', E'2024-07-15', NULL, E'2024-07-25', E'EM07-P', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'6a7c1b7d-5435-4a93-97c5-14d94975eab9', E'b612751b-9b92-4cd8-a21f-abd3fe96631b', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30A/ES/EM09-L', NULL, E'7112', E'2024-07-15', NULL, E'2024-07-25', E'EM09-L', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437', E'2025-01-15 14:24:51.437'),
(E'171814bc-f4d4-46d3-a335-e9b5826e2640', E'b612751b-9b92-4cd8-a21f-abd3fe96631b', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30A/ES/EM09-P', NULL, E'5431', E'2024-07-15', NULL, E'2024-07-25', E'EM09-P', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437', E'2025-01-15 14:24:51.437'),
(E'7f8dcbd9-027e-432d-a1b6-90c1912956ec', E'decbd741-9db0-41a5-857d-67c8031d77fe', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30E/ES/EM08-L', NULL, E'L65T', E'2024-07-15', NULL, E'2024-07-25', E'EM08-L', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'50994f8b-808f-460f-97d3-fa6a132e1ea0', E'decbd741-9db0-41a5-857d-67c8031d77fe', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30E/ES/EM08-P', NULL, E'E4IQ', E'2024-07-15', NULL, E'2024-07-25', E'EM08-P', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'9485cb00-0e65-4a52-abf1-7b9c89884d06', E'7273f7cf-11e8-47de-bdc9-5f5575f45acc', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30H/ES/EM06-AC', NULL, NULL, E'2024-07-15', NULL, E'2024-07-25', E'EM06-AC', E'{"details": "restored"}', NULL, NULL, NULL, NULL, E'Live', E'2026-04-06 18:03:48.329', E'2026-04-06 18:03:48.329'),
(E'00e74740-a42d-47b1-a3b8-ef57bdc314b1', E'7273f7cf-11e8-47de-bdc9-5f5575f45acc', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30H/ES/EM06-L', NULL, E'QEVV', E'2024-07-15', NULL, E'2024-07-25', E'EM06-L', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'385c2a67-96be-4989-9d8c-32142c80886d', E'7273f7cf-11e8-47de-bdc9-5f5575f45acc', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30H/ES/EM06-P', NULL, E'9077', E'2024-07-15', NULL, E'2024-07-25', E'EM06-P', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437', E'2025-01-15 14:24:51.437'),
(E'e18d9975-6629-419e-9569-6d43746e484a', E'7273f7cf-11e8-47de-bdc9-5f5575f45acc', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30H/ES/EM06-SR', NULL, NULL, E'2024-07-15', NULL, E'2024-07-25', E'EM06-SR', E'{"details": "restored"}', NULL, NULL, NULL, NULL, E'Live', E'2026-04-06 18:03:48.363', E'2026-04-06 18:03:48.363'),
(E'f0180a16-70d3-4fa7-8d7a-ea972b5edb10', E'7273f7cf-11e8-47de-bdc9-5f5575f45acc', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30H/ES/EM06-VAV', NULL, NULL, E'2024-07-15', NULL, E'2024-07-25', E'EM06-VAV', E'{"details": "restored"}', NULL, NULL, NULL, NULL, E'Live', E'2026-04-06 18:03:48.359', E'2026-04-06 18:03:48.359'),
(E'79e7b360-69ea-449f-8027-d22713b43c40', E'65cf9e55-1c67-4abf-b35a-817e2d34901d', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30I/ES/EM05-L', NULL, E'UWK3', E'2024-07-15', NULL, E'2024-07-25', E'EM05-L', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'02d9c99a-aa50-4b2e-8d01-f927ebd48892', E'65cf9e55-1c67-4abf-b35a-817e2d34901d', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30I/ES/EM05-P', NULL, E'48AD', E'2024-07-15', NULL, E'2024-07-25', E'EM05-P', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'03b6280e-8c34-4d8c-8537-f90c9ad96277', E'af4ce40b-2f7c-4301-aa05-c06b37d3e383', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30G/ES/EM03-L', NULL, E'83I8', E'2024-07-15', NULL, E'2024-07-25', E'EM03-L', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'68c9ab5a-ef28-4282-8a2b-33b3b5536fda', E'af4ce40b-2f7c-4301-aa05-c06b37d3e383', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30G/ES/EM03-P', NULL, E'VR8J', E'2024-07-15', NULL, E'2024-07-25', E'EM03-P', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2025-01-15 14:24:51.437454', E'2025-01-15 14:24:51.437454'),
(E'09bcd303-e17f-468c-bd3b-6a5ee3133e95', E'438b095a-a95b-418d-acb9-b59f51250e62', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30L/ES/EM11', NULL, NULL, E'2024-07-15', NULL, E'2024-07-25', E'EM11 (DB-SR_Main)', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2026-04-10 10:20:53.73', E'2026-04-10 10:20:53.73'),
(E'04cc00e8-01bd-4edd-b444-b9dcc76d921f', E'438b095a-a95b-418d-acb9-b59f51250e62', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30L/ES/EM11-L', NULL, NULL, E'2024-07-15', NULL, E'2024-07-25', E'EM11-L', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2026-04-10 10:20:53.75', E'2026-04-10 10:20:53.75'),
(E'4c755b27-7743-40ed-9471-1e39dd65b953', E'438b095a-a95b-418d-acb9-b59f51250e62', E'd3754691-7b3f-45af-8455-8248de2f92a9', E'SJC_2021/LSJC_2021/30L/ES/EM11-P', NULL, NULL, E'2024-07-15', NULL, E'2024-07-25', E'EM11-P', E'{"details": "restored"}', NULL, NULL, E'{}', NULL, E'Live', E'2026-04-10 10:20:53.753', E'2026-04-10 10:20:53.753');


--
-- Data for Name: AssetDataPointName; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
-- Empty COPY block skipped for core."AssetDataPointName"


--
-- Data for Name: AssetDataPoint; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
-- Empty COPY block skipped for core."AssetDataPoint"


--
-- Data for Name: AssetDocumentGroup; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
-- Empty COPY block skipped for core."AssetDocumentGroup"


--
-- Data for Name: AssetDocumentFile; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
-- Empty COPY block skipped for core."AssetDocumentFile"


--
-- Data for Name: AssetDocumentation; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
-- Empty COPY block skipped for core."AssetDocumentation"


--
-- Data for Name: AssetRelationship; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
-- Empty COPY block skipped for core."AssetRelationship"


--
-- Data for Name: ModuleGroup; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
INSERT INTO core."ModuleGroup" (id, parent_id, name, "order", "createdAt", "updatedAt") VALUES
(E'398c54bc-0fae-4228-87f0-cdb81b68c355', NULL, E'Operations Management', E'1', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'6b1882ee-782a-43a0-be8e-4c7470abb559', NULL, E'Sustainability', E'2', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'075f1457-abfb-4567-98b0-fe1271931834', NULL, E'Workplace Management', E'3', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'aabe5db3-e044-4fa2-b713-424e88295af2', NULL, E'Visualization', E'4', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'284634b8-dd71-43eb-88ae-2776cde0760c', NULL, E'Configurations', E'5', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'44f2fc4d-6b8c-48ef-9bfb-2bf1f90f2036', E'6b1882ee-782a-43a0-be8e-4c7470abb559', E'Energy Consumption', E'1', E'2025-05-07 13:42:37.188791', E'2025-05-07 13:42:37.188791'),
(E'e61b14ea-dadc-47c3-bd72-04855891052d', E'6b1882ee-782a-43a0-be8e-4c7470abb559', E'sjsapigw', E'99', E'2025-05-07 13:42:37.377711', E'2025-05-07 13:42:37.377711'),
(E'2b9a03b0-0faa-4049-9be1-94c6fe3f8a57', E'6b1882ee-782a-43a0-be8e-4c7470abb559', E'Energy Emission', E'3', E'2025-05-25 17:26:23.302463', E'2025-05-25 17:26:23.302463'),
(E'c238afc4-cf5c-4996-9704-9fe4466c07fc', E'6b1882ee-782a-43a0-be8e-4c7470abb559', E'Data Gateway', E'5', E'2025-05-07 13:42:38.144639', E'2025-05-07 13:42:38.144639'),
(E'a76cb2ad-2683-45f5-a4c4-d109cd7b15fe', E'6b1882ee-782a-43a0-be8e-4c7470abb559', E'Reporting', E'4', E'2025-05-21 09:20:40.433168', E'2025-05-21 09:20:40.433168'),
(E'dccd300d-c89c-46fe-a422-1784dd19591d', E'6b1882ee-782a-43a0-be8e-4c7470abb559', E'Utilities', E'2', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952');


--
-- Data for Name: Module; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
INSERT INTO core."Module" (id, module_group_id, name, module_identifier, "isEnabled", "order", "createdAt", "updatedAt") VALUES
(E'3474d890-45b1-4ca1-b39c-3045afce3766', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Space Management', E'2', E't', E'2', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'56098593-d530-4495-88eb-848e6a8c175b', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Store Management', E'7', E't', E'7', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'4f5452b9-afbc-4c30-a685-1d2a0c717371', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Work Order', E'8', E't', E'8', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'd54f34ab-05b4-4ffe-8b97-2628e002b657', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Spare Part Management', E'9', E't', E'9', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'e3967ee1-54f3-49cd-a498-a8b9e03b0842', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Procurement', E'10', E't', E'10', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'0d8062fb-33df-476e-8b26-da307c38937f', E'398c54bc-0fae-4228-87f0-cdb81b68c355', E'Work Order', E'1', E't', E'1', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'6a9d4262-9899-49c9-974f-2e5ecb8306c7', E'398c54bc-0fae-4228-87f0-cdb81b68c355', E'Inspection & Checklist', E'2', E't', E'2', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'398c54bc-0fae-4228-87f0-cdb81b68c355', E'Spare Part Management', E'3', E't', E'3', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'398c54bc-0fae-4228-87f0-cdb81b68c355', E'Store Management', E'4', E't', E'4', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'11eaafe8-3a7c-4106-8d1a-b5c53142775c', E'398c54bc-0fae-4228-87f0-cdb81b68c355', E'Warranty / Tracking', E'5', E't', E'5', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'01557b8c-f0cd-44ec-8881-7de441f499cc', E'6b1882ee-782a-43a0-be8e-4c7470abb559', E'Waste Management', E'2', E't', E'2', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'b8736cc7-441a-4604-98a1-b89c5d05996d', E'6b1882ee-782a-43a0-be8e-4c7470abb559', E'IAQ', E'3', E't', E'3', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'33d8fc73-a066-4954-a036-5f4826837d83', E'6b1882ee-782a-43a0-be8e-4c7470abb559', E'IoT Sensor', E'4', E't', E'4', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'165b8f97-eb0d-4327-b5f3-33be4c374e28', E'075f1457-abfb-4567-98b0-fe1271931834', E'Facilities Booking', E'1', E't', E'1', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'682406e1-c5a5-4b96-bbbd-ecd71051c10c', E'075f1457-abfb-4567-98b0-fe1271931834', E'Procurement', E'2', E't', E'2', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'ffd3e0d2-6fdf-4e69-873c-ba0f4a17fecc', E'075f1457-abfb-4567-98b0-fe1271931834', E'Permit To Work', E'3', E't', E'3', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'79fe63b3-4ed2-493b-b3ef-87d092ec3c9c', E'aabe5db3-e044-4fa2-b713-424e88295af2', E'Space Information', E'1', E't', E'1', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'0286498c-e1a3-4b54-9af7-071fc81b2342', E'aabe5db3-e044-4fa2-b713-424e88295af2', E'Asset Information', E'2', E't', E'2', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'06feeb7d-ccaa-4460-844c-38e1047f3b09', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Group & Notification', E'3', E't', E'3', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Location Management', E'2', E't', E'2', E'2025-05-07 13:45:39.155129', E'2025-05-07 13:45:39.155129'),
(E'14ab258a-25df-4b9b-93d4-767414201504', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Role Management', E'5', E't', E'5', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'dccd300d-c89c-46fe-a422-1784dd19591d', E'Electrical', E'1', E't', E'1', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'8088b587-50fa-4235-b7b7-70190ef485f2', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'User Management', E'4', E't', E'4', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'694b86ad-6429-43ac-a00c-7b141603ea7e', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Workflow Management', E'6', E't', E'6', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Asset Management', E'1', E't', E'1', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'be1d64d1-c229-419f-9709-1a89b8933c2c', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Ws', E'99', E't', E'99', E'2025-05-07 13:45:39.155129', E'2025-05-07 13:45:39.155129'),
(E'93fed0f5-c91e-433c-ba05-9c4c6bf96a9c', E'e61b14ea-dadc-47c3-bd72-04855891052d', E'sjsapigw', E'Sustainability/sjsapigw', E't', E'2', E'2025-05-07 13:45:39.155129', E'2025-05-07 13:45:39.155129'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'44f2fc4d-6b8c-48ef-9bfb-2bf1f90f2036', E'Chiller', E'EC/Chiller', E't', E'1', E'2025-05-07 13:45:39.155129', E'2025-05-07 13:45:39.155129'),
(E'9190b988-a60a-4fa1-b5e1-6e92f7ace79c', E'44f2fc4d-6b8c-48ef-9bfb-2bf1f90f2036', E'Waste', E'EC/Waste', E't', E'3', E'2025-05-07 13:45:39.155129', E'2025-05-07 13:45:39.155129'),
(E'90d0362a-1739-45b0-8910-ed5bda34fa14', E'44f2fc4d-6b8c-48ef-9bfb-2bf1f90f2036', E'IAQ', E'EC/IAQ', E't', E'2', E'2025-05-07 13:45:39.155129', E'2025-05-07 13:45:39.155129'),
(E'10670708-7700-4b82-a7df-29e3260935ef', E'44f2fc4d-6b8c-48ef-9bfb-2bf1f90f2036', E'Printer', E'EC/Printer', E't', E'4', E'2025-05-07 13:45:39.155129', E'2025-05-07 13:45:39.155129'),
(E'4c29451d-799e-4bbd-a937-8dc499da3615', E'dccd300d-c89c-46fe-a422-1784dd19591d', E'Gas', E'Utility/Gas', E't', E'3', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'dccd300d-c89c-46fe-a422-1784dd19591d', E'Water', E'Utility/Water', E't', E'2', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'2b9a03b0-0faa-4049-9be1-94c6fe3f8a57', E'Embodied Carbon', E'EE/Embodied Carbon', E't', E'1', E'2025-05-25 17:29:04.602606', E'2025-05-25 17:29:04.602606'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'2b9a03b0-0faa-4049-9be1-94c6fe3f8a57', E'Combined Carbon', E'EE/Combined Carbon', E't', E'3', E'2025-12-09 15:28:02.530514', E'2025-12-09 15:28:02.530514'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'2b9a03b0-0faa-4049-9be1-94c6fe3f8a57', E'Operational Carbon', E'EE/Operational Carbon', E't', E'2', E'2025-05-25 17:29:04.685775', E'2025-05-25 17:29:04.685775'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'a76cb2ad-2683-45f5-a4c4-d109cd7b15fe', E'ESG Reporting', E'Sustainability/Reporting', E't', E'1', E'2025-05-21 09:21:44.266378', E'2025-05-21 09:21:44.266378'),
(E'c46ca321-41e6-4846-9472-02c8900eb51c', E'c238afc4-cf5c-4996-9704-9fe4466c07fc', E'Data Gateway', E'Sustainability/DataGW', E't', E'1', E'2025-05-07 13:45:39.155129', E'2025-05-07 13:45:39.155129'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Smart Config', E'EC/SmartConfig', E't', E'11', E'2025-05-07 13:45:39.155129', E'2025-05-07 13:45:39.155129'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Visual Interface Config', E'Sustainability/VisualInterfaceConfig', E't', E'12', E'2025-05-07 13:45:39.155129', E'2025-05-07 13:45:39.155129'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'284634b8-dd71-43eb-88ae-2776cde0760c', E'Core System Config', E'Sustainability/CoreSystemConfig', E't', E'13', E'2025-05-07 13:45:39.155129', E'2025-05-07 13:45:39.155129');


--
-- Data for Name: Permission; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
INSERT INTO core."Permission" (module_id, permission_key, name, "createdAt", "updatedAt") VALUES
(E'3474d890-45b1-4ca1-b39c-3045afce3766', E'space:CreateSpace', E'Create Spaces', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'3474d890-45b1-4ca1-b39c-3045afce3766', E'space:DeleteSpace', E'Delete Spaces', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'3474d890-45b1-4ca1-b39c-3045afce3766', E'space:ExportSpace', E'Export Space', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'3474d890-45b1-4ca1-b39c-3045afce3766', E'space:GetSpace', E'Get Space', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'3474d890-45b1-4ca1-b39c-3045afce3766', E'space:GetTreeHierarchy', E'Get Tree Hierarchy', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'3474d890-45b1-4ca1-b39c-3045afce3766', E'space:ListSpaceDropdown', E'List Space Dropdown', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'3474d890-45b1-4ca1-b39c-3045afce3766', E'space:UpdateSpace', E'Update Spaces', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'3474d890-45b1-4ca1-b39c-3045afce3766', E'space:ListSpaceAccess', E'List Space Access', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'3474d890-45b1-4ca1-b39c-3045afce3766', E'space:GetSpaceAccess', E'Get Space Access', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'3474d890-45b1-4ca1-b39c-3045afce3766', E'space:CreateSpaceAccess', E'Create Space Access', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'3474d890-45b1-4ca1-b39c-3045afce3766', E'space:DeleteSpaceAccess', E'Delete Space Access', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'location:GetLocation', E'Get Location', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'location:GetTreeHierarchy', E'Get Tree Hierarchy', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'location:ExportLocation', E'Export Location', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:CreateESGReportTemplate', E'Create ESG Report Template', E'2025-06-20 18:03:36.859038', E'2025-06-20 18:03:36.859038'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:AddESGSectionToTemplate', E'Add ESG Section To Template', E'2025-06-20 18:03:36.919463', E'2025-06-20 18:03:36.919463'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:DeleteESGSectionFromTemplate', E'Delete ESG Section From Template', E'2025-06-20 18:03:36.968542', E'2025-06-20 18:03:36.968542'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:ModifyESGTemplateSectionQuestions', E'Modify ESG Template Section Questions', E'2025-06-20 18:03:37.017872', E'2025-06-20 18:03:37.017872'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpdateESGReportTemplate', E'Update ESG Report Template', E'2025-06-20 18:03:37.071697', E'2025-06-20 18:03:37.071697'),
(E'be1d64d1-c229-419f-9709-1a89b8933c2c', E'ws:Checklist', E'Ws Checklist', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'be1d64d1-c229-419f-9709-1a89b8933c2c', E'ws:Inspection', E'Ws Inspection', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'be1d64d1-c229-419f-9709-1a89b8933c2c', E'ws:Procurement', E'Ws Procurement', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'be1d64d1-c229-419f-9709-1a89b8933c2c', E'ws:ResourceBooking', E'Ws ResourceBooking', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'be1d64d1-c229-419f-9709-1a89b8933c2c', E'ws:SparePartManagement', E'Ws SparePartManagement', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'be1d64d1-c229-419f-9709-1a89b8933c2c', E'ws:StoreManagement', E'Ws StoreManagement', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'be1d64d1-c229-419f-9709-1a89b8933c2c', E'ws:WarrantyTracking', E'Ws WarrantyTracking', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'be1d64d1-c229-419f-9709-1a89b8933c2c', E'ws:WorkOrder', E'Ws WorkOrder', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'14ab258a-25df-4b9b-93d4-767414201504', E'role:ListRole', E'List Roles', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'14ab258a-25df-4b9b-93d4-767414201504', E'role:GetRole', E'Get Role', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'14ab258a-25df-4b9b-93d4-767414201504', E'role:CreateRole', E'Create Role', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'14ab258a-25df-4b9b-93d4-767414201504', E'role:UpdateRole', E'Update Role', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'14ab258a-25df-4b9b-93d4-767414201504', E'role:DeleteRole', E'Delete Role', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'8088b587-50fa-4235-b7b7-70190ef485f2', E'user:ListUser', E'List Users', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'8088b587-50fa-4235-b7b7-70190ef485f2', E'user:GetUser', E'Get User', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'8088b587-50fa-4235-b7b7-70190ef485f2', E'user:ConfigureUser', E'Configure User', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'8088b587-50fa-4235-b7b7-70190ef485f2', E'user:UpdateUser', E'Update User', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'8088b587-50fa-4235-b7b7-70190ef485f2', E'user:DeleteUser', E'Delete User', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'location:CreateLocation', E'Create Locations', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'location:DeleteLocation', E'Delete Locations', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'location:UpdateLocation', E'Update Locations', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpdateESGTemplateSection', E'Update ESG Template Section', E'2025-06-20 18:03:37.121611', E'2025-06-20 18:03:37.121611'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:DeleteESGReportTemplate', E'Delete ESG Report Template', E'2025-06-20 18:03:37.175352', E'2025-06-20 18:03:37.175352'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetESGReportTemplate', E'Get ESG Report Template', E'2025-06-20 18:03:37.227428', E'2025-06-20 18:03:37.227428'),
(E'6a9d4262-9899-49c9-974f-2e5ecb8306c7', E'inspection:CreateChecklist', E'Create Checklist', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6a9d4262-9899-49c9-974f-2e5ecb8306c7', E'inspection:DeleteChecklist', E'Delete Checklist', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6a9d4262-9899-49c9-974f-2e5ecb8306c7', E'inspection:GetChecklist', E'Get Checklist', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6a9d4262-9899-49c9-974f-2e5ecb8306c7', E'inspection:ListChecklist', E'List Checklist', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6a9d4262-9899-49c9-974f-2e5ecb8306c7', E'inspection:UpdateChecklist', E'Update Checklist', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'06feeb7d-ccaa-4460-844c-38e1047f3b09', E'notification:CreateNotificationGroup', E'Create Notification Group', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'06feeb7d-ccaa-4460-844c-38e1047f3b09', E'notification:DeleteNotificationGroup', E'DeleteNotificationGroup', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'06feeb7d-ccaa-4460-844c-38e1047f3b09', E'notification:GetNotificationGroup', E'Get Notification Group', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'06feeb7d-ccaa-4460-844c-38e1047f3b09', E'notification:ListNotificationGroup', E'List Notification Group', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'06feeb7d-ccaa-4460-844c-38e1047f3b09', E'notification:UpdateNotificationGroup', E'Update Notification Group', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'location:DeleteSite', E'Delete Site', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'location:ListSite', E'List Site', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'location:UpdateSite', E'Update Site', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'sparepart:BulkImport', E'Bulk Import', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'sparepart:CreateSparePart', E'Create Spare Part', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'sparepart:CreateSparePartClassification', E'Create Spare Part Classification', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'sparepart:DeleteSparePart', E'Delete Spare Part', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'sparepart:DeleteSparePartClassification', E'Delete Spare Part Classification', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'sparepart:ExportSparePart', E'Export Spare Part', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'sparepart:GetSparePart', E'Get Spare Part', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'sparepart:GetSparePartClassification', E'Get Spare Part Classification', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'sparepart:ListSparePart', E'List Spare Part', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'sparepart:ListSparePartClassification', E'List Spare Part Classification', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'sparepart:UpdateSparePart', E'Update Spare Part', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b8de1a7d-0f65-42a7-80b1-63de5cb396a2', E'sparepart:UpdateSparePartClassification', E'Update Spare Part Classification', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:CollectStoreItem', E'Collect Store Item', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:CreateStoreItem', E'Create Store Item', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:DeleteStoreItem', E'Delete Store Item', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:GetStoreItem', E'Get Store Item', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:GetStoreItemEvent', E'Get Store Item Events', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:ListStoreItem', E'List Store Item', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:ListStoreItemEvents', E'List Store Item Events', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:RequestStoreItem', E'Request Store Item', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:UpdateStoreItem', E'Update Store Item', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'694b86ad-6429-43ac-a00c-7b141603ea7e', E'workflow:GetModule', E'Get Module', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'694b86ad-6429-43ac-a00c-7b141603ea7e', E'workflow:SaveWorkflow', E'Save Workflow', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'location:GetSite', E'Get Sites', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'location:CreateSite', E'Create Site', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:ReturnStoreItem', E'Return Store Item', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:CreateStoreItemClassification', E'Create Store Item Classification', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:DeleteStoreItemClassification', E'Delete Store Item Classification', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:ListStoreItemClassification', E'List Store Item Classification', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'881d1b7b-79b1-499d-87f3-09ecccb02d7e', E'store:UpdateStoreItemClassification', E'Update Store Item Classification', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6a9d4262-9899-49c9-974f-2e5ecb8306c7', E'inspection:ListInspection', E'List Inspection', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6a9d4262-9899-49c9-974f-2e5ecb8306c7', E'inspection:GetInspection', E'Get Inspection', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6a9d4262-9899-49c9-974f-2e5ecb8306c7', E'inspection:UpdateInspection', E'Update Inspection', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6a9d4262-9899-49c9-974f-2e5ecb8306c7', E'inspection:DeleteInspection', E'Delete Inspection', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6a9d4262-9899-49c9-974f-2e5ecb8306c7', E'inspection:RunInspection', E'Run Inspection', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6a9d4262-9899-49c9-974f-2e5ecb8306c7', E'inspection:CreateInspection', E'Create Inspection', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetESGReportTemplateSections', E'Get ESG Report Template Sections', E'2025-06-20 18:03:37.276563', E'2025-06-20 18:03:37.276563'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetESGReportTemplateQuestions', E'Get ESG Report Template Questions', E'2025-06-20 18:03:37.327206', E'2025-06-20 18:03:37.327206'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:DownloadESGReportPDF', E'Download ESG Report (PDF)', E'2025-06-26 02:39:03.969296', E'2025-06-26 02:39:03.969296'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:DownloadESGReportDOCX', E'Download ESG Report (DOCX)', E'2025-06-26 02:39:03.969296', E'2025-06-26 02:39:03.969296'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:CreateESGReportAnswerTemplateAsync', E'Create ESG Report Answer Template', E'2025-07-18 13:14:44.645846', E'2025-07-18 13:14:44.645846'),
(E'14ab258a-25df-4b9b-93d4-767414201504', E'role:GetPermissions', E'Get All Permissions', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'6c844c91-912c-4c93-9484-bde77d67257d', E'location:ListLocation', E'List Location', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetEfficiencySystemWidgetAsync', E'Get Efficiency System Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737');
INSERT INTO core."Permission" (module_id, permission_key, name, "createdAt", "updatedAt") VALUES
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetEfficiencyComponentWidgetAsync', E'Get Efficiency Component Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetEfficiencyVsLoadAsync', E'Get Efficiency Vs Load', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetEfficiencyAsync', E'Get Efficiency', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetHeatBalanceLoadAsync', E'Get Heat Balance Load', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetHeatBalanceWidgetAsync', E'Get Heat Balance Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetHeatBalanceSystemWidgetAsync', E'Get Heat Balance System Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetCoolingLoadAsync', E'Get Cooling Load', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetCoolingLoadHeatRejectionAsync', E'Get Cooling Load Heat Rejection', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetCoolingLoadProfileWidgetAsync', E'Get Cooling Load Profile Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetCoolingLoadProfileSystemWidgetAsync', E'Get Cooling Load Profile System Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetTemperatureAsync', E'Get Temperature', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetTemperatureWidgetAsync', E'Get Temperature Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetTemperatureSystemWidgetAsync', E'Get Temperature System Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetEfficiencyWidgetAsync', E'Get Efficiency Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetFlowAsync', E'Get Flow', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetFlowWidgetAsync', E'Get Flow Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetFlowSystemWidgetAsync', E'Get Flow System Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetConsistencyCheckAsync', E'Get Consistency Check', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetSystemPowerConsistencyCheckWidgetAsync', E'Get System Power Consistency Check Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetSystemTemperatureConsistencyCheckWidgetAsync', E'Get System Temperature Consistency Check Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetSystemFlowConsistencyCheckWidgetAsync', E'Get System Flow Consistency Check Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetConsistencyCheckWidgetAsync', E'Get Consistency Check Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'93fed0f5-c91e-433c-ba05-9c4c6bf96a9c', E'sjsapigw:RefreshRouteCache', E'Refresh Route Cache', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetPowerSystemWidgetAsync', E'Get Power System Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetPowerSystemEnergyUseAsync', E'Get Power System Energy Use', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetPowerAsync', E'Get Power', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetPowerWidgetAsync', E'Get Power Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetComparisonMeterSubMeterWidgetAsync', E'Get Comparison Meter Sub Meter Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetComparisonConsumptionAsync', E'Get Comparison Consumption', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetSmartMeterEfficiencyOverviewWidgetAsync', E'Get Smart Meter Efficiency Overview Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetSmartMeterAreaWiseEfficiencyWidgetAsync', E'Get Smart Meter Area Wise Efficiency Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetSmartMeterEfficiencyWidgetAsync', E'Get Smart Meter Efficiency Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetSmartMeterAreaWiseUsageTableAsync', E'Get Smart Meter Area Wise Usage Table', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetSmartMeterUsageAsync', E'Get Smart Meter Usage', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetSmartMeterAreaWiseWaterBreakdownAsync', E'Get Smart Meter Area Wise Water Breakdown', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetWaterUtilityConsumptionAsync', E'Get Water Utility Consumption', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetUtilityTariffAsync', E'Get Utility Tariff', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetUtilityEfficiencyIndexAsync', E'Get Utility Efficiency Index', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetUtilityOperationalCostAsync', E'Get Utility Operational Cost', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetUtilityTotalUsageCostWidgetAsync', E'Get Utility Total Usage Cost Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:UpsertUtilityMonthlyBill', E'Upsert Utility Monthly Bill', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetUtilityMonthlyBill', E'Get Utility Monthly Bill', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetSmartMeterAreaWiseUsageAsync', E'Get Smart Meter Area Wise Usage', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetUtilityMonthlyBill', E'Get Utility Monthly Bill', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:UpsertElectricityMonthlyBill', E'Upsert Electricity Monthly Bill', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetComparisonMeterSubMeterWidgetAsync', E'Get Comparison Meter Sub Meter Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetComparisonConsumptionAsync', E'Get Comparison Consumption', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetMetersConsistencyCheckTableAsync', E'Get Meters Consistency Check Table', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetElectricityUsageAsync', E'Get Electricity Usage', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetElectricityUtilityConsumptionAsync', E'Get Electricity Utility Consumption', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetElectricityTariffAsync', E'Get Electricity Tariff', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetElectricalOperationalCostAsync', E'Get Electrical Operational Cost', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetUtilityEnergyUseIntensityAsync', E'Get Utility Energy Use Intensity', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetUtilityConsumptionTableWidgetAsync', E'Get Utility Consumption Table Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetUtilityTotalUsageCostWidgetAsync', E'Get Utility Total Usage Cost Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetAreaElectricityUseAsync', E'Get Area Electricity Use', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetAreaElectricityBreakdownAsync', E'Get Area Electricity Breakdown', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetAreaWiseElectricityUsageTableAsync', E'Get Area Wise Electricity Usage Table', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemElectricityUseOverviewAsync', E'Get System Electricity Use Overview', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemElectricityUseAsync', E'Get System Electricity Use', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemElectricityBreakdownAsync', E'Get System Electricity Breakdown', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemAreaWiseElectricityUsageAsync', E'Get System Area Wise Electricity Usage', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemAreaWiseElectricityUsageTableAsync', E'Get System Area Wise Electricity Usage Table', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemAreaWiseLightingUsageTableAsync', E'Get System Area Wise Lighting Usage Table', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemAreaWiseLightingUsageAsync', E'Get System Area Wise Lighting Usage', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemAreaWisePlugloadUsageTableAsync', E'Get System Area Wise Plugload Usage Table', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemAreaWisePlugloadUsageAsync', E'Get System Area Wise Plugload Usage', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetAreaWiseElectricityUsageAsync', E'Get Area Wise Electricity Usage', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetAreaEnergyPerformanceOverviewWidgetAsync', E'Get Area Energy Performance Overview Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetAreaDensityOverviewWidgetAsync', E'Get Area Density Overview Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetElectricalEfficiencyIndexOverviewWidgetAsync', E'Get Electrical Efficiency Index Overview Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemElectricalEfficiencyIndexOverviewWidgetAsync', E'Get System Electrical Efficiency Index Overview Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemElectricalUsageIntensityOverviewWidgetAsync', E'Get System Electrical Usage Intensity Overview Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemEnergyUsageWidgetAsync', E'Get System Energy Usage Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemPlugloadEnergyWidgetAsync', E'Get System Plugload Energy Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemPlugloadDensityWidgetAsync', E'Get System Plugload Density Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemLightingEnergyWidgetAsync', E'Get System Lighting Energy Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetSystemLightingDensityWidgetAsync', E'Get System Lighting Density Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetElectricalUsageIndexOverviewWidgetAsync', E'Get Electrical Usage Index Overview Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:ESGReportAnswerCreateAsync', E'ESG Report Answer Create', E'2025-06-20 22:34:55.813272', E'2025-06-20 22:34:55.813272'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:ESGReportAnswerUpdateAsync', E'ESG Report Answer Update', E'2025-06-20 22:34:55.901394', E'2025-06-20 22:34:55.901394'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetTenantsOfBuildingAsync', E'Get Tenants Of Building', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetLandlordTotalConsumptionAsync', E'Get Landlord Total Consumption', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetTenantTotalConsumptionAsync', E'Get Tenant Total Consumption', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetYearlyElectricityUsageBreakdownAsync', E'Get Yearly Electricity Usage Breakdown', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetPremiseConsumptionAsync', E'Get Premise Consumption', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetTopTwentyTenantsConsumptionAsync', E'Get Top Twenty Tenants Consumption', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetTenantMonthlyConsumptionReadingAsync', E'Get Tenant Monthly Consumption Reading', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'4c29451d-799e-4bbd-a937-8dc499da3615', E'gas:GetUtilityConsumptionTableWidgetAsync', E'Get Utility Consumption Table Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'4c29451d-799e-4bbd-a937-8dc499da3615', E'gas:GetGasUtilityConsumptionAsync', E'Get Gas Utility Consumption', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'4c29451d-799e-4bbd-a937-8dc499da3615', E'gas:GetUtilityOperationalCostAsync', E'Get Utility Operational Cost', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'4c29451d-799e-4bbd-a937-8dc499da3615', E'gas:GetUtilityTariffAsync', E'Get Utility Tariff', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'4c29451d-799e-4bbd-a937-8dc499da3615', E'gas:GetUtilityWidgetAsync', E'Get Utility Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'4c29451d-799e-4bbd-a937-8dc499da3615', E'gas:GetGasMonthlyBillAsync', E'Get Gas Monthly Bill', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'4c29451d-799e-4bbd-a937-8dc499da3615', E'gas:UpsertGasMonthlyBillAsync', E'Upsert Gas Monthly Bill', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'9190b988-a60a-4fa1-b5e1-6e92f7ace79c', E'waste:GetTotalWasteAsync', E'Get Total Waste', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'9190b988-a60a-4fa1-b5e1-6e92f7ace79c', E'waste:GetWasteByCategoryAsync', E'Get Waste By Categories', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'9190b988-a60a-4fa1-b5e1-6e92f7ace79c', E'waste:GetRecycledVSCollectedAsync', E'Get Recycled Vs Collected', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'9190b988-a60a-4fa1-b5e1-6e92f7ace79c', E'waste:GetWasteRecordAsync', E'Get Waste Record', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'9190b988-a60a-4fa1-b5e1-6e92f7ace79c', E'waste:GetWasteRecordBreakdownAsync', E'Get Waste Record Breakdown', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737');
INSERT INTO core."Permission" (module_id, permission_key, name, "createdAt", "updatedAt") VALUES
(E'9190b988-a60a-4fa1-b5e1-6e92f7ace79c', E'waste:InsertMonthlyWasteRecordAsync', E'Insert Monthly Waste Record', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'9190b988-a60a-4fa1-b5e1-6e92f7ace79c', E'waste:InsertMonthlyWasteRecordFromExcelAsync', E'Insert Monthly Waste Record From Excel', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'10670708-7700-4b82-a7df-29e3260935ef', E'printer:GetTotalUsageWidgetAsync', E'Get Total Usage Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'10670708-7700-4b82-a7df-29e3260935ef', E'printer:GetTotalCostWidgetAsync', E'Get Total Cost Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'10670708-7700-4b82-a7df-29e3260935ef', E'printer:GetPrinterUsageAndCostAsync', E'Get Printer Usage And Cost', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'10670708-7700-4b82-a7df-29e3260935ef', E'printer:GetPrinterUsageAsync', E'Get Printer Usage', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'10670708-7700-4b82-a7df-29e3260935ef', E'printer:UploadMonthlyPrinterUsageAsync', E'Upload Monthly Printer Usage', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'10670708-7700-4b82-a7df-29e3260935ef', E'printer:UploadMonthlyPrinterUsageFromExcelAsync', E'Upload Monthly Printer Usage From Excel ', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'10670708-7700-4b82-a7df-29e3260935ef', E'printer:GetPrinterUsageBreakdownAsync', E'Get Printer Usage Breakdown', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'9190b988-a60a-4fa1-b5e1-6e92f7ace79c', E'waste:GetFormTemplateAsync', E'Get Waste Form Template', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'10670708-7700-4b82-a7df-29e3260935ef', E'printer:GetFormTemplateAsync', E'Get Printer Form Template', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'90d0362a-1739-45b0-8910-ed5bda34fa14', E'iaq:GetWidgetOverviewAsync', E'Get Widget Overview', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'90d0362a-1739-45b0-8910-ed5bda34fa14', E'iaq:GetSeriesOverviewAsync', E'Get Series Overview', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'90d0362a-1739-45b0-8910-ed5bda34fa14', E'iaq:GetSeriesAsync', E'Get Series', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'90d0362a-1739-45b0-8910-ed5bda34fa14', E'iaq:GetSeriesStatisticsWidgetAsync', E'Get Series Statistics Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'90d0362a-1739-45b0-8910-ed5bda34fa14', E'iaq:GetLocationWiseIAQDataAsync', E'Get Location Wise IAQ Data', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'90d0362a-1739-45b0-8910-ed5bda34fa14', E'iaq:DeleteHealthyRangeByIdAsync', E'Delete Healthy Range By Id', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'90d0362a-1739-45b0-8910-ed5bda34fa14', E'iaq:UpdateHealthyRangeByIdAsync', E'Update Healthy Range By Id', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'90d0362a-1739-45b0-8910-ed5bda34fa14', E'iaq:GetHealthyRangeByParentLocationIdAsync', E'Get Healthy Range By Parent Location Id', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'90d0362a-1739-45b0-8910-ed5bda34fa14', E'iaq:GetHealthyRangePaginatedAsync', E'Get Healthy Range Paginated', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'90d0362a-1739-45b0-8910-ed5bda34fa14', E'iaq:GetHealthyRangeByIdAsync', E'Get Healthy Range By Id', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'90d0362a-1739-45b0-8910-ed5bda34fa14', E'iaq:CreateHealthyRangeAsync', E'Create Healthy Range', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationDeleteSeriesFilterMetaDataAsync', E'Delete Series Filter Metadata from Existing UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationGetSeriesFilterByIdentifierAsync', E'Get Series Filter Metadata By Identifier', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationAddPerformanceMatrixMetaDataAsync', E'Add Performance Matrix Metadata to Existing UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationDeletePerformanceMatrixMetaDataAsync', E'Delete Performance Matrix Metadata from Existing UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationGetPerformanceMatrixByIdentifierAsync', E'Get Performance Matrix Metadata By Identifier', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationAddSeriesConfigurationAsync', E'Add Series Configuration to Existing UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationDeleteSeriesConfigurationAsync', E'Delete Series Configuration from Existing UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationGetSeriesConfigurationByIdAsync', E'Get Series Configuration By Identifier', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationDeleteAsync', E'Delete UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationGetAllAsync', E'Get All UI Visual Configurations', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:ESGReportAnswerGetAsync', E'Get ESG Report Answer', E'2025-06-20 22:34:55.987095', E'2025-06-20 22:34:55.987095'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:ESGReportQuestionsCreateAsync', E'Create ESG Report Questions', E'2025-06-20 23:29:39.364862', E'2025-06-20 23:29:39.364862'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:ESGReportQuestionsUpdateAsync', E'Update ESG Report Questions', E'2025-06-20 23:29:39.456406', E'2025-06-20 23:29:39.456406'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:ESGReportQuestionsDeleteAsync', E'Delete ESG Report Questions', E'2025-06-20 23:29:39.60418', E'2025-06-20 23:29:39.60418'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:ESGReportQuestionsGetAsync', E'Get ESG Report Questions', E'2025-06-20 23:29:39.696105', E'2025-06-20 23:29:39.696105'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:ESGReportQuestionsGetAllAsync', E'Get All ESG Report Questions', E'2025-06-20 23:29:39.794747', E'2025-06-20 23:29:39.794747'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:ESGReportQuestionsGetAllWithPaginationAsync', E'Get All With Pagination ESG Report Questions', E'2025-06-20 23:29:39.945332', E'2025-06-20 23:29:39.945332'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpdateESGReportAnswerTemplateAsync', E'Update ESG Report Answer Template', E'2025-07-18 13:14:44.740041', E'2025-07-18 13:14:44.740041'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:DeleteESGReportAnswerTemplateAsync', E'Delete ESG Report Answer Template', E'2025-07-18 13:14:44.825837', E'2025-07-18 13:14:44.825837'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetByIdESGReportAnswerTemplateAsync', E'Get By Id ESG Report Answer Template', E'2025-07-18 13:14:44.904054', E'2025-07-18 13:14:44.904054'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetESGEmissionFactorsAsync', E'Get ESG Emission Factors', E'2025-08-20 15:29:13.330252', E'2025-08-20 15:29:13.330252'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationGetByIdentifierAsync', E'Get UI Visual Configuration By Identifier', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationGetPaginatedAsync', E'Get UI Visual Configurations With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationUpdateAsync', E'Update UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:APIGWDeleteRouteAsync', E'Delete APIGW Route', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:APIGWGetAllRouteWithPaginationAsync', E'Get All APIGW Routes With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:APIGWUpdateRouteAsync', E'Update APIGW Route', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualMetaDataTemplateCreateAsync', E'Create UI Visual Metadata Template', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualMetaDataTemplateDeleteAsync', E'Delete UI Visual Metadata Template', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualMetaDataTemplateGetByIdAsync', E'Get UI Visual Metadata Template By Id', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualMetaDataTemplateGetPaginatedAsync', E'Get UI Visual Metadata Templates With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualMetaDataTemplateUpdateAsync', E'Update UI Visual Metadata Template', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationAddFormTemplateMetaDataAsync', E'Add Form Template Metadata to Existing UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'c46ca321-41e6-4846-9472-02c8900eb51c', E'datagw:ChillerInsertAsync', E'Insert Chiller reading data', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'c46ca321-41e6-4846-9472-02c8900eb51c', E'datagw:ElectricalInsertAsync', E'Insert Electrical reading data', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'c46ca321-41e6-4846-9472-02c8900eb51c', E'datagw:GasInsertAsync', E'Insert Gas reading data', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'c46ca321-41e6-4846-9472-02c8900eb51c', E'datagw:IaqInsertAsync', E'Insert IAQ reading data', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'c46ca321-41e6-4846-9472-02c8900eb51c', E'datagw:PrinterInsertAsync', E'Insert Printer reading data', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'c46ca321-41e6-4846-9472-02c8900eb51c', E'datagw:WasteInsertAsync', E'Insert Waste reading data', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'c46ca321-41e6-4846-9472-02c8900eb51c', E'datagw:WaterInsertAsync', E'Insert Water reading data', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpsertESGWasteDataFromExcel', E'Upsert ESG Waste Data From Excel', E'2025-06-23 04:34:26.600124', E'2025-06-23 04:34:26.600124'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpsertESGWaterDataFromExcel', E'Upsert ESG Water Data From Excel', E'2025-06-23 04:34:26.600124', E'2025-06-23 04:34:26.600124'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpsertESGOperationalEnergyDataFromExcel', E'Upsert ESG Operational Energy Data From Excel', E'2025-06-23 04:34:26.600124', E'2025-06-23 04:34:26.600124'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetByQuestionTypeESGReportAnswerTemplateAsync', E'Get By Question Type ESG Report Answer Template', E'2025-07-18 13:14:44.987783', E'2025-07-18 13:14:44.987783'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetAllWithPaginationESGReportAnswerTemplateAsync', E'Get All With Pagination ESG Report Answer Template', E'2025-07-18 13:14:45.074296', E'2025-07-18 13:14:45.074296'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:CreateESGReportQuestionAnswerTopicAsync', E'Create ESG Report Question Answer Topic', E'2025-07-18 13:14:45.1763', E'2025-07-18 13:14:45.1763'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpdateESGReportQuestionAnswerTopicAsync', E'Update ESG Report Question Answer Topic', E'2025-07-18 13:14:45.261991', E'2025-07-18 13:14:45.261991'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:DeleteESGReportQuestionAnswerTopicAsync', E'Delete ESG Report Question Answer Topic', E'2025-07-18 13:14:45.34376', E'2025-07-18 13:14:45.34376'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetByIdESGReportQuestionAnswerTopicAsync', E'Get By Id ESG Report Question Answer Topic', E'2025-07-18 13:14:45.424603', E'2025-07-18 13:14:45.424603'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetByQuestionTypeESGReportQuestionAnswerTopicAsync', E'Get By Question Type ESG Report Question Answer Topic', E'2025-07-18 13:14:45.52155', E'2025-07-18 13:14:45.52155'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:PerformanceMatrixCreateAsync', E'Create Performance Matrix', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:PerformanceMatrixDeleteAsync', E'Delete Performance Matrix', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:PerformanceMatrixGetAllAsync', E'Get All Performance Matrices', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:PerformanceMatrixGetByIdAsync', E'Get Performance Matrix By Id', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:PerformanceMatrixGetPaginatedAsync', E'Get Performance Matrices With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:PerformanceMatrixUpdateAsync', E'Update Performance Matrix', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:GFACreateAsync', E'Create GFA', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:GFADeleteAsync', E'Delete GFA', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:GFAGetAllAsync', E'Get All GFAs', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetAllWithPaginationESGReportQuestionAnswerTopicAsync', E'Get All With Pagination ESG Report Question Answer Topic', E'2025-07-18 13:14:45.603506', E'2025-07-18 13:14:45.603506'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:CreateESGReportTemplateFromReport', E'Create ESG Report Template From Report', E'2025-08-07 09:55:00.101256', E'2025-08-07 09:55:00.101256'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetAllWithPaginationESGEmissionFactorsAsync', E'Get All With Pagination ESG Emission Factors', E'2025-08-20 15:29:13.409553', E'2025-08-20 15:29:13.409553'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:CreateESGEmissionFactorsAsync', E'Create ESG Emission Factors', E'2025-08-20 15:29:13.485039', E'2025-08-20 15:29:13.485039'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpdateESGEmissionFactorsAsync', E'Update ESG Emission Factors', E'2025-08-20 15:29:13.589635', E'2025-08-20 15:29:13.589635'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:DeleteESGEmissionFactorsAsync', E'Delete ESG Emission Factors', E'2025-08-20 15:29:13.66751', E'2025-08-20 15:29:13.66751'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetESGEmissionFactorsByIdAsync', E'Get ESG Emission Factors By Id', E'2025-08-20 15:29:13.784087', E'2025-08-20 15:29:13.784087'),
(E'd3c71404-ad0b-49b5-bfef-b8d48845c046', E'water:GetUtilityConsumptionTableWidgetAsync', E'Get Utility Consumption Table Widget', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationDeleteFormTemplateMetaDataAsync', E'Delete Form Template Metadata from Existing UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationGetFormTemplateByIdentifierAsync', E'Get Form Template Metadata By Identifier', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationAddBillTemplateMetaDataAsync', E'Add Bill Template Metadata to Existing UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationDeleteBillTemplateMetaDataAsync', E'Delete Bill Template Metadata from Existing UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationGetBillTemplateByIdentifierAsync', E'Get Bill Template Metadata By Identifier', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationAddSeriesFilterMetaDataAsync', E'Add Series Filter Metadata to Existing UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:APIGWGetAllRouteAsync', E'Get All APIGW Routes', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:APIGWGetAllHostAsync', E'Get All APIGW Hosts', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:APIGWCreateHostAsync', E'Create APIGW Host', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetElectricityCostBreakdown', E'Get Electricity Cost Breakdown', E'2025-10-16 16:01:04.975265', E'2025-10-16 16:01:04.975265'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetGWPLifetimeEmbodiedCarbonOverviewAsync', E'Get GWP Lifetime EmbodiedCarbon Overview', E'2025-11-14 15:21:47.788613', E'2025-11-14 15:21:47.788613');
INSERT INTO core."Permission" (module_id, permission_key, name, "createdAt", "updatedAt") VALUES
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetGWPLifetimeEmissionBreakdownOverviewAsync', E'Get GWP Lifetime Emission Breakdown Overview', E'2025-11-14 15:21:47.788613', E'2025-11-14 15:21:47.788613'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:APIGWDeleteHostAsync', E'Delete APIGW Host', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:APIGWGetAllHostWithPaginationAsync', E'Get All APIGW Hosts With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:APIGWGetHostAsync', E'Get APIGW Host', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:APIGWUpdateHostAsync', E'Update APIGW Host', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:APIGWCreateRouteAsync', E'Create APIGW Route', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:APIGWGetRouteAsync', E'Get APIGW Route', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetGWPLifetimeMapOverviewAsync', E'Get GWP Lifetime Map Overview', E'2025-11-14 15:21:47.788613', E'2025-11-14 15:21:47.788613'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetGWPLifetimeScatterPlotOverviewAsync', E'Get GWP Lifetime Scatter Plot Overview', E'2025-11-14 15:21:47.788613', E'2025-11-14 15:21:47.788613'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetODLifetimeEmbodiedCarbonOverviewAsync', E'Get Ozone Depletion Lifetime EmbodiedCarbon Overview', E'2025-11-14 16:06:52.701887', E'2025-11-14 16:06:52.701887'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:UnitConversionDeleteAsync', E'Delete Unit Conversion', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:UnitConversionGetAllAsync', E'Get All Unit Conversions', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:UnitConversionGetAllWithPaginationAsync', E'Get All Unit Conversions With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:UnitConversionGetAsync', E'Get Unit Conversion', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:UnitConversionUpdateAsync', E'Update Unit Conversion', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:StatusDefinitionCreateAsync', E'Create Status Definition', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:StatusDefinitionDeleteAsync', E'Delete Status Definition', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:StatusDefinitionGetAllAsync', E'Get All Status Definitions', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:StatusDefinitionGetAllWithPaginationAsync', E'Get All Status Definitions With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:CreateESGReportFromTemplate', E'Create ESG Report From Template', E'2025-06-24 01:41:36.17267', E'2025-06-24 01:41:36.17267'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetESGReport', E'Get ESG Report', E'2025-06-24 01:41:36.17267', E'2025-06-24 01:41:36.17267'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpdateESGReport', E'Update ESG Report', E'2025-06-24 01:41:36.17267', E'2025-06-24 01:41:36.17267'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:DeleteESGReport', E'Delete ESG Report', E'2025-06-24 01:41:36.17267', E'2025-06-24 01:41:36.17267'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetAllESGReports', E'Get All ESG Reports', E'2025-06-24 01:41:36.17267', E'2025-06-24 01:41:36.17267'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetESGReportsWithPagination', E'Get ESG Reports With Pagination', E'2025-06-24 01:41:36.17267', E'2025-06-24 01:41:36.17267'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:CreateESGReport', E'Create ESG Report', E'2025-06-24 01:41:36.17267', E'2025-06-24 01:41:36.17267'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:AddSectionToESGReport', E'Add Section to ESG Report', E'2025-06-24 01:42:51.743241', E'2025-06-24 01:42:51.743241'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:DeleteSectionFromESGReport', E'Delete Section From ESG Report', E'2025-06-24 01:42:51.743241', E'2025-06-24 01:42:51.743241'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetSectionsOfESGReport', E'Get Sections of ESG Report', E'2025-06-24 01:42:51.743241', E'2025-06-24 01:42:51.743241'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:ModifyESGReportSectionQuestions', E'Modify ESG Report Section Questions', E'2025-06-24 01:42:51.743241', E'2025-06-24 01:42:51.743241'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:StatusDefinitionGetAsync', E'Get Status Definition', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:StatusDefinitionUpdateAsync', E'Update Status Definition', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetESGReportSectionQuestions', E'Get ESG Report Section Questions', E'2025-06-24 01:42:51.743241', E'2025-06-24 01:42:51.743241'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:GFAGetByIdAsync', E'Get GFA By Id', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:GFAGetByLocationIdAsync', E'Get GFAs By Location Id', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:GFAGetPaginatedAsync', E'Get GFA With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:GFAUpdateAsync', E'Update GFA', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:UnitConversionCreateAsync', E'Create Unit Conversion', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:PerformanceMatrixSetupCreateAsync', E'Create Performance Matrix Setup', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:PerformanceMatrixSetupDeleteAsync', E'Delete Performance Matrix Setup', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:PerformanceMatrixSetupGetAllAsync', E'Get All Performance Matrix Setups', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:SystemRateCreateAsync', E'Create System Rate', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:SystemRateDeleteAsync', E'Delete System Rate', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:SystemRateGetAllWithPaginationAsync', E'Get All System Rates With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:SystemRateGetAsync', E'Get System Rate', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:SystemRateUpdateAsync', E'Update System Rate', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a68d814b-8f19-4eee-b39f-aa7a2496e1d1', E'viconfig:UIVisualConfigurationCreateAsync', E'Create UI Visual Configuration', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpdateSectionForESGReport', E'Update Section for ESG Report', E'2025-06-24 01:42:51.743241', E'2025-06-24 01:42:51.743241'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetODLifetimeEmissionBreakdownOverviewAsync', E'Get Ozone Depletion Lifetime Emission Breakdown Overview', E'2025-11-14 16:06:52.701887', E'2025-11-14 16:06:52.701887'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetODLifetimeMapOverviewAsync', E'Get Ozone Depletion Lifetime Map Overview', E'2025-11-14 16:06:52.701887', E'2025-11-14 16:06:52.701887'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetODLifetimeScatterPlotOverviewAsync', E'Get Ozone Depletion Lifetime Scatter Plot Overview', E'2025-11-14 16:06:52.701887', E'2025-11-14 16:06:52.701887'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetEmbodiedCarbonAnnualAsync', E'Get Embodied Carbon Annual', E'2025-11-14 17:44:17.820337', E'2025-11-14 17:44:17.820337'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetEmissionBreakdownAnnualAsync', E'Get Emission Breakdown Annual', E'2025-11-14 17:44:17.910554', E'2025-11-14 17:44:17.910554'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetScatterPlotAnnualAsync', E'Get Scatter Plot Annual', E'2025-11-14 17:44:18.000719', E'2025-11-14 17:44:18.000719'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMapAnnualAsync', E'Get Map Annual', E'2025-11-14 17:44:18.076709', E'2025-11-14 17:44:18.076709'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetODEmbodiedCarbonAnnualAsync', E'Get Ozone depletion Embodied Carbon Annual', E'2025-11-14 18:40:52.534042', E'2025-11-14 18:40:52.534042'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetODEmissionBreakdownAnnualAsync', E'Get Ozone depletion Emission Breakdown Annual', E'2025-11-14 18:40:52.625468', E'2025-11-14 18:40:52.625468'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetODScatterPlotAnnualAsync', E'Get Ozone depletion Scatter Plot Annual', E'2025-11-14 18:40:52.765173', E'2025-11-14 18:40:52.765173'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetODMapAnnualAsync', E'Get Ozone depletion Map Annual', E'2025-11-14 18:40:52.845554', E'2025-11-14 18:40:52.845554'),
(E'b9a69cf4-6c81-4255-a2aa-dafac5d2ea02', E'chiller:GetFlowRatioAsync', E'Get Flow Ratio', E'2025-11-17 10:55:17.773979', E'2025-11-17 10:55:17.773979'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetGWPHighlightsEmbodiedCarbonEmissionsAsync', E'Get GWP Highlights Embodied Carbon Emissions', E'2025-11-18 23:43:15.019662', E'2025-11-18 23:43:15.019662'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetGWPHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Get GWP Highlights Project Wise Carbon Intensity Breakdown', E'2025-11-18 23:43:15.041433', E'2025-11-18 23:43:15.041433'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:BaselineCreateAsync', E'Create Baseline', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:BaselineDeleteAsync', E'Delete Baseline', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:BaselineGetAllAsync', E'Get All Baselines', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:BaselineGetByIdAsync', E'Get Baseline By Id', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:BaselineGetPaginatedAsync', E'Get Baselines With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:BaselineUpdateAsync', E'Update Baseline', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:PerformanceMatrixSetupGetByIdAsync', E'Get Performance Matrix Setup By Id', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:PerformanceMatrixSetupGetPaginatedAsync', E'Get Performance Matrix Setup With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'a9e7c47b-a795-40b2-98df-27cdb50ac018', E'smartconfig:PerformanceMatrixSetupUpdateAsync', E'Update Performance Matrix Setup', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:LandlordTenantGetAsync', E'Get Landlord Tenant', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:LandlordTenantUpdateAsync', E'Update Landlord Tenant', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:AssetDataPointCreateAsync', E'Create Asset Data Point', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:AssetDataPointDeleteAsync', E'Delete Asset Data Point', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:AssetDataPointGetAllAsync', E'Get All Asset Data Points', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:AssetDataPointGetAllWithPaginationAsync', E'Get All Asset Data Points With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:AssetDataPointGetAsync', E'Get Asset Data Point', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:AssetDataPointUpdateAsync', E'Update Asset Data Point', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataPointCreateAsync', E'Create Data Point', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataPointDeleteAsync', E'Delete Data Point', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataPointGetAllAsync', E'Get All Data Points', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataPointGetAllWithPaginationAsync', E'Get All Data Points With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataPointUpdateAsync', E'Update Data Point', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:ValueUnitCreateAsync', E'Create Value Unit', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:ValueUnitDeleteAsync', E'Delete Value Unit', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:ValueUnitGetAllAsync', E'Get All Value Units', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:ValueUnitGetAllWithPaginationAsync', E'Get All Value Units With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:ValueUnitGetAsync', E'Get Value Unit', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:ValueUnitUpdateAsync', E'Update Value Unit', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataFieldUpdateAsync', E'Update Data Field', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SJSModuleGetAllAsync', E'Get All SJS Modules', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SJSModuleGetAllWithPaginationAsync', E'Get All SJS Modules With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataFieldCreateAsync', E'Create Data Field', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataFieldDeleteAsync', E'Delete Data Field', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataFieldGetAllAsync', E'Get All Data Fields', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataFieldGetAllWithPaginationAsync', E'Get All Data Fields With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataFieldGetAsync', E'Get Data Field', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataObjectCreateAsync', E'Create Data Object', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataObjectDeleteAsync', E'Delete Data Object', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737');
INSERT INTO core."Permission" (module_id, permission_key, name, "createdAt", "updatedAt") VALUES
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataObjectGetAllAsync', E'Get All Data Objects', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SystemDeviceAssetDatapointCreateAsync', E'Create System Device Asset Datapoint', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SystemDeviceAssetDatapointDeleteAsync', E'Delete System Device Asset Datapoint', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SystemDeviceAssetDatapointGetAllWithPaginationAsync', E'Get All System Device Asset Datapoints With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SystemDeviceAssetDatapointGetAsync', E'Get System Device Asset Datapoint', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SystemDeviceAssetDatapointUpdateAsync', E'Update System Device Asset Datapoint', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DeviceSystemCreateAsync', E'Create Device System', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DeviceSystemDeleteAsync', E'Delete Device System', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DeviceSystemGetAllWithPaginationAsync', E'Get All Device Systems With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataPointGetAsync', E'Get Data Point', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SJSModuleGetAsync', E'Get SJS Module', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SJSModuleUpdateAsync', E'Update SJS Module', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SJSEnumsGetAllSJSCustomEnumsAsync', E'Get All SJS Custom Enums', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SJSEnumsGetEnumListByNameAsync', E'Get Enum List By Name', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SubAssetDeleteAsync', E'Delete Sub Asset', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SubAssetGetAllWithPaginationAsync', E'Get All Sub Assets With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SubAssetGetAsync', E'Get Sub Asset', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SubAssetUpdateAsync', E'Update Sub Asset', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataCategoryCreateAsync', E'Create Data Category', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataCategoryDeleteAsync', E'Delete Data Category', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataCategoryGetAllWithPaginationAsync', E'Get All Data Categories With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataCategoryGetAsync', E'Get Data Category', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataCategoryUpdateAsync', E'Update Data Category', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SubAssetCreateAsync', E'Create Sub Asset', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DeviceSystemGetAsync', E'Get Device System', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DeviceSystemUpdateAsync', E'Update Device System', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:LandlordTenantAssetDatapointCreateAsync', E'Create Landlord Tenant Asset Datapoint', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:LandlordTenantAssetDatapointDeleteAsync', E'Delete Landlord Tenant Asset Datapoint', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:LandlordTenantAssetDatapointGetAllWithPaginationAsync', E'Get All Landlord Tenant Asset Datapoints With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:LandlordTenantAssetDatapointGetAsync', E'Get Landlord Tenant Asset Datapoint', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:LandlordTenantAssetDatapointUpdateAsync', E'Update Landlord Tenant Asset Datapoint', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:LandlordTenantCreateAsync', E'Create Landlord Tenant', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:LandlordTenantDeleteAsync', E'Delete Landlord Tenant', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:LandlordTenantGetAllWithPaginationAsync', E'Get All Landlord Tenants With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataObjectGetAllWithPaginationAsync', E'Get All Data Objects With Pagination', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataObjectGetAsync', E'Get Data Object', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:DataObjectUpdateAsync', E'Update Data Object', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SJSModuleCreateAsync', E'Create SJS Module', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'637d6d0a-5f31-4938-b814-74cb58b758f4', E'coresysconfig:SJSModuleDeleteAsync', E'Delete SJS Module', E'2025-05-07 13:47:03.40737', E'2025-05-07 13:47:03.40737'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSiteEnergyUsageSeriesAsync', E'Get Site Energy Usage Series', E'2025-05-25 17:33:20.529201', E'2025-05-25 17:33:20.529201'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpsertESGProjectInformationFromExcel', E'Upsert ESG Project Information From Excel', E'2025-05-21 09:22:53.946191', E'2025-05-21 09:22:53.946191'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetESGReportQuestionCharts', E'Get ESG Report Question Charts', E'2025-06-24 09:57:18.184105', E'2025-06-24 09:57:18.184105'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetTotalSiteEnergyUsageWidgetAsync', E'Get Total Site Energy Usage Widget', E'2025-05-25 17:33:20.60914', E'2025-05-25 17:33:20.60914'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetTotalWholeLifecycleImpactWidgetAsync', E'Get Total Whole Lifecycle Impact Widget', E'2025-05-26 13:09:37.674437', E'2025-05-26 13:09:37.674437'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetWholeLifecycleImpactSeriesAsync', E'Get Whole Lifecycle Impact Series', E'2025-05-26 13:09:37.600892', E'2025-05-26 13:09:37.600892'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:ImportAsset', E'Import Asset', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:ExportAsset', E'Export Asset', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:DeleteAsset', E'Delete Asset', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:UpdateAsset', E'Update Asset', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:CreateAsset', E'Create Asset', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:GetAsset', E'Get Asset', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:ListAssetDropdown', E'List Asset Dropdown', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:ListAsset', E'List Asset', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:DeleteAssetClassification', E'Delete Asset Classification', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:UpdateAssetClassification', E'Update Asset Classification', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:CreateAssetClassification', E'Create Asset Classification', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:GetAssetClassification', E'Get Asset Classification', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:ListAssetClassificationDropdown', E'List Asset Classification Dropdown', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:DeleteAssetDataPoint', E'Delete Asset Data Point', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:UpdateAssetDataPoint', E'Update Asset Data Point', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:CreateAssetDataPoint', E'Create Asset Data Point', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:GetAssetDataPoint', E'Get Asset Data Point', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:ListAssetDataPoint', E'List Asset Data Point', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:DeleteAssetDataPointName', E'Delete Asset Data Point Name', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:UpdateAssetDataPointName', E'Update Asset Data Point Name', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:CreateAssetDataPointName', E'Create Asset Data Point Name', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:GetAssetDataPointName', E'Get Asset Data Point Name', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:ListAssetDataPointNameDropdown', E'List Asset Data Point Name Dropdown', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:ListAssetDataPointName', E'List Asset Data Point Name', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:UploadAssetDocumentFile', E'Upload Asset Document File', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:DeleteAssetDocumentFile', E'Delete Asset Document File', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:DeleteAssetDocumentGroup', E'Delete Asset Document Group', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:UpdateAssetDocumentGroup', E'Update Asset Document Group', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:CreateAssetDocumentGroup', E'Create Asset Document Group', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:GetAssetDocumentGroup', E'Get Asset Document Group', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:ListAssetDocumentGroupDropdown', E'List Asset Document Group Dropdown', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:ListAssetDocumentGroup', E'List Asset Document Group', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:DeleteAssetRelationship', E'Delete Asset Relationship', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:CreateAssetRelationship', E'Create Asset Relationship', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:GetAssetRelationship', E'Get Asset Relationship', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:ListAssetRelationship', E'List Asset Relationship', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:UntagAssetDocumentation', E'Untag Asset Documentation', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'5b87e269-8d4e-433f-89fa-e87a619aff5b', E'asset:TagAssetDocumentation', E'Tag Asset Documentation', E'2025-06-03 13:50:48.357608', E'2025-06-03 13:50:48.357608'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpsertESGEmbodiedCarbonDataFromExcel', E'Upsert ESG Embodied Carbon Data From Excel', E'2025-05-29 14:59:27.110213', E'2025-05-29 14:59:27.110213'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:ModifyESGQuestionCharts', E'Modify ESG Question Charts', E'2025-06-24 09:57:18.184105', E'2025-06-24 09:57:18.184105'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetPaginatedESGReportCharts', E'Get Paginated ESG Report Charts', E'2025-06-24 09:57:18.184105', E'2025-06-24 09:57:18.184105'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetESGReportChart', E'Get ESG Report Chart', E'2025-06-24 09:57:18.184105', E'2025-06-24 09:57:18.184105'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:DeleteESGReportChart', E'Delete ESG Report Chart', E'2025-06-24 09:57:18.184105', E'2025-06-24 09:57:18.184105'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:UpdateESGReportChart', E'Update ESG Report Chart', E'2025-06-24 09:57:18.184105', E'2025-06-24 09:57:18.184105'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:CreateESGReportChart', E'Create ESG Report Chart', E'2025-06-24 09:57:18.184105', E'2025-06-24 09:57:18.184105'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetGWPHighlightsCumulativeLifeCycleEmissionsAsync', E'Get GWP Highlights Cumulative Life Cycle Emissions', E'2025-11-18 23:43:15.059684', E'2025-11-18 23:43:15.059684'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetGWPHighlightsTopEmissionCategoriesAsync', E'Get GWP Highlights Top Emission Categories', E'2025-11-18 23:43:15.068666', E'2025-11-18 23:43:15.068666'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetGWPHighlightsPastYearCarbonIntensityAsync', E'Get GWP Highlights Past Year Carbon Intensity', E'2025-11-18 23:43:15.077705', E'2025-11-18 23:43:15.077705'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetGWPHighlightsPastYearEnergyConsumptionVsRenewableAsync', E'Get GWP Highlights Past Year Energy Consumption vs Renewable Generation', E'2025-11-18 23:43:15.087474', E'2025-11-18 23:43:15.087474'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAcidificationLifetimeEmbodiedCarbonOverviewAsync', E'Get Acidification Lifetime Embodied Carbon Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAcidificationLifetimeEmissionBreakdownOverviewAsync', E'Get Acidification Lifetime Emission Breakdown Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAcidificationLifetimeScatterPlotOverviewAsync', E'Get Acidification Lifetime Scatter Plot Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAcidificationLifetimeMapOverviewAsync', E'Get Acidification Lifetime Map Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetEutrophicationLifetimeEmbodiedCarbonOverviewAsync', E'Get Eutrophication Lifetime Embodied Carbon Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetEutrophicationLifetimeEmissionBreakdownOverviewAsync', E'Get Eutrophication Lifetime Emission Breakdown Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145');
INSERT INTO core."Permission" (module_id, permission_key, name, "createdAt", "updatedAt") VALUES
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetEutrophicationLifetimeScatterPlotOverviewAsync', E'Get Eutrophication Lifetime Scatter Plot Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetEutrophicationLifetimeMapOverviewAsync', E'Get Eutrophication Lifetime Map Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetOFLifetimeEmbodiedCarbonOverviewAsync', E'Get Ozone Formation Lifetime Embodied Carbon Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetOFLifetimeEmissionBreakdownOverviewAsync', E'Get Ozone Formation Lifetime Emission Breakdown Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetOFLifetimeScatterPlotOverviewAsync', E'Get Ozone Formation Lifetime Scatter Plot Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetOFLifetimeMapOverviewAsync', E'Get Ozone Formation Lifetime Map Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetDoNRELifetimeEmbodiedCarbonOverviewAsync', E'Get Depletion of Non-Renewable Energy Lifetime Embodied Carbon Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetDoNRELifetimeEmissionBreakdownOverviewAsync', E'Get Depletion of Non-Renewable Energy Lifetime Emission Breakdown Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetDoNRELifetimeScatterPlotOverviewAsync', E'Get Depletion of Non-Renewable Energy Lifetime Scatter Plot Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetDoNRELifetimeMapOverviewAsync', E'Get Depletion of Non-Renewable Energy Lifetime Map Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMDLifetimeEmbodiedCarbonOverviewAsync', E'Get Mineral Depletion Lifetime Embodied Carbon Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMDLifetimeEmissionBreakdownOverviewAsync', E'Get Mineral Depletion Lifetime Emission Breakdown Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMDLifetimeScatterPlotOverviewAsync', E'Get Mineral Depletion Lifetime Scatter Plot Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMDLifetimeMapOverviewAsync', E'Get Mineral Depletion Lifetime Map Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetFWULifetimeEmbodiedCarbonOverviewAsync', E'Get Freshwater Use Lifetime Embodied Carbon Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetFWULifetimeEmissionBreakdownOverviewAsync', E'Get Freshwater Use Lifetime Emission Breakdown Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetFWULifetimeScatterPlotOverviewAsync', E'Get Freshwater Use Lifetime Scatter Plot Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetFWULifetimeMapOverviewAsync', E'Get Freshwater Use Lifetime Map Overview', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAcEmbodiedCarbonAnnualAsync', E'Get Embodied Carbon (Ac) Annual', E'2025-11-19 23:11:57.182503', E'2025-11-19 23:11:57.182503'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAcEmissionBreakdownAnnualAsync', E'Get Emission Breakdown (Ac) Annual', E'2025-11-19 23:11:57.271559', E'2025-11-19 23:11:57.271559'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAcScatterPlotAnnualAsync', E'Get Scatter Plot (Ac) Annual', E'2025-11-19 23:11:57.349382', E'2025-11-19 23:11:57.349382'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAcMapAnnualAsync', E'Get Map (Ac) Annual', E'2025-11-19 23:11:57.428445', E'2025-11-19 23:11:57.428445'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetDoNREEmbodiedCarbonAnnualAsync', E'Get Embodied Carbon (DoNRE) Annual', E'2025-11-19 23:23:24.433417', E'2025-11-19 23:23:24.433417'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetDoNREEmissionBreakdownAnnualAsync', E'Get Emission Breakdown (DoNRE) Annual', E'2025-11-19 23:23:24.509488', E'2025-11-19 23:23:24.509488'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetDoNREScatterPlotAnnualAsync', E'Get Scatter Plot (DoNRE) Annual', E'2025-11-19 23:23:24.585335', E'2025-11-19 23:23:24.585335'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetDoNREMapAnnualAsync', E'Get Map (DoNRE) Annual', E'2025-11-19 23:23:24.660341', E'2025-11-19 23:23:24.660341'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetEuEmbodiedCarbonAnnualAsync', E'Get Embodied Carbon (Eu) Annual', E'2025-11-19 23:29:18.457694', E'2025-11-19 23:29:18.457694'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetEuEmissionBreakdownAnnualAsync', E'Get Emission Breakdown (Eu) Annual', E'2025-11-19 23:29:18.534657', E'2025-11-19 23:29:18.534657'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetEuScatterPlotAnnualAsync', E'Get Scatter Plot (Eu) Annual', E'2025-11-19 23:29:18.607439', E'2025-11-19 23:29:18.607439'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetEuMapAnnualAsync', E'Get Map (Eu) Annual', E'2025-11-19 23:29:18.690404', E'2025-11-19 23:29:18.690404'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetFWUEmbodiedCarbonAnnualAsync', E'Get Embodied Carbon (FWU) Annual', E'2025-11-19 23:35:30.201833', E'2025-11-19 23:35:30.201833'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetFWUEmissionBreakdownAnnualAsync', E'Get Emission Breakdown (FWU) Annual', E'2025-11-19 23:35:30.285253', E'2025-11-19 23:35:30.285253'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetFWUScatterPlotAnnualAsync', E'Get Scatter Plot (FWU) Annual', E'2025-11-19 23:35:30.367339', E'2025-11-19 23:35:30.367339'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetFWUMapAnnualAsync', E'Get Map (FWU) Annual', E'2025-11-19 23:35:30.44661', E'2025-11-19 23:35:30.44661'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMDEmbodiedCarbonAnnualAsync', E'Get Embodied Carbon (MD) Annual', E'2025-11-19 23:40:53.857519', E'2025-11-19 23:40:53.857519'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMDEmissionBreakdownAnnualAsync', E'Get Emission Breakdown (MD) Annual', E'2025-11-19 23:40:53.938648', E'2025-11-19 23:40:53.938648'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMDScatterPlotAnnualAsync', E'Get Scatter Plot (MD) Annual', E'2025-11-19 23:40:54.012404', E'2025-11-19 23:40:54.012404'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMDMapAnnualAsync', E'Get Map (MD) Annual', E'2025-11-19 23:40:54.086457', E'2025-11-19 23:40:54.086457'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetOFEmbodiedCarbonAnnualAsync', E'Get Embodied Carbon (OF) Annual', E'2025-11-19 23:47:13.065321', E'2025-11-19 23:47:13.065321'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetOFEmissionBreakdownAnnualAsync', E'Get Emission Breakdown (OF) Annual', E'2025-11-19 23:47:13.141302', E'2025-11-19 23:47:13.141302'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetOFScatterPlotAnnualAsync', E'Get Scatter Plot (OF) Annual', E'2025-11-19 23:47:13.217283', E'2025-11-19 23:47:13.217283'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetOFMapAnnualAsync', E'Get Map (OF) Annual', E'2025-11-19 23:47:13.293207', E'2025-11-19 23:47:13.293207'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPHighlightsOperationalCarbonEmissionsAsync', E'Get GWP Highlights Operational Carbon Emissions', E'2025-11-28 18:07:15.938462', E'2025-11-28 18:07:15.938462'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Get GWP Highlights Project Wise Carbon Intensity Breakdown', E'2025-11-28 18:07:15.954695', E'2025-11-28 18:07:15.954695'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPHighlightsCumulativeLifeCycleEmissionsAsync', E'Get GWP Highlights Cumulative Life Cycle Emissions', E'2025-11-28 18:07:15.965905', E'2025-11-28 18:07:15.965905'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPHighlightsTopEmissionCategoryAsync', E'Get GWP Highlights Top Emission Category', E'2025-11-28 18:07:15.976453', E'2025-11-28 18:07:15.976453'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPHighlightsPastYearCarbonIntensityAsync', E'Get GWP Highlights Past Year Carbon Intensity', E'2025-11-28 18:07:15.987432', E'2025-11-28 18:07:15.987432'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPHighlightsPastYearEnergyConsumptionVsRenewableAsync', E'Get GWP Highlights Past Year Energy Consumption Vs Renewable', E'2025-11-28 18:07:15.997002', E'2025-11-28 18:07:15.997002'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPLifetimeOperationalCarbonOverviewAsync', E'Get GWP Lifetime Operational Carbon Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPLifetimeEmissionBreakdownOverviewAsync', E'Get GWP Lifetime Emission Breakdown Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPLifetimeMapOverviewAsync', E'Get GWP Lifetime Map Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPLifetimeScatterPlotOverviewAsync', E'Get GWP Lifetime Scatter Plot Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetECLifetimeEnergyConsumptionOverviewAsync', E'Get EC Lifetime Energy Consumption Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetECLifetimeEmissionBreakdownOverviewAsync', E'Get EC Lifetime Emission Breakdown Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetECLifetimeScatterPlotOverviewAsync', E'Get EC Lifetime Scatter Plot Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetECLifetimeMapOverviewAsync', E'Get EC Lifetime Map Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetWaterLifetimeConsumptionOverviewAsync', E'Get Water Lifetime Consumption Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetWaterLifetimeConsumptionBreakdownOverviewAsync', E'Get Water Lifetime Consumption Breakdown Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetWaterLifetimeScatterPlotOverviewAsync', E'Get Water Lifetime Scatter Plot Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetWaterLifetimeMapOverviewAsync', E'Get Water Lifetime Map Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetCEWLifetimeWasteGenerationOverviewAsync', E'Get CEW Lifetime Waste Generation Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetCEWLifetimeWasteGenerationBreakdownOverviewAsync', E'Get CEW Lifetime Waste Generation Breakdown Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetCEWLifetimeWasteScatterPlotOverviewAsync', E'Get CEW Lifetime Waste Scatter Plot Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetCEWLifetimeWasteMapOverviewAsync', E'Get CEW Lifetime Waste Map Overview', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetCEWWasteGenerationAnnualAsync', E'Get Waste Generation Annual', E'2025-12-01 22:07:49.402341', E'2025-12-01 22:07:49.402341'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetWasteGenerationBreakdownAnnualAsync', E'Get Waste Generation Breakdown Annual', E'2025-12-01 22:07:49.482214', E'2025-12-01 22:07:49.482214'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetWasteScatterPlotAnnualAsync', E'Get Waste Scatter Plot Annual', E'2025-12-01 22:07:49.561214', E'2025-12-01 22:07:49.561214'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetWasteMapAnnualAsync', E'Get Waste Map Annual', E'2025-12-01 22:07:49.63874', E'2025-12-01 22:07:49.63874'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetEnergyConsumptionAnnualAsync', E'Get Energy Consumption Annual', E'2025-12-01 22:30:19.354572', E'2025-12-01 22:30:19.354572'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetEnergyConsumptionBreakdownAnnualAsync', E'Get Energy Consumption Breakdown Annual', E'2025-12-01 22:30:19.432902', E'2025-12-01 22:30:19.432902'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetECScatterPlotAnnualAsync', E'Get Energy Consumption Scatter Plot Annual', E'2025-12-01 22:30:19.511739', E'2025-12-01 22:30:19.511739'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetECMapAnnualAsync', E'Get Energy Consumption Map Annual', E'2025-12-01 22:30:19.588675', E'2025-12-01 22:30:19.588675'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPOperationalCarbonAnnualAsync', E'Get GWP Operational Carbon Annual', E'2025-12-01 22:43:47.135648', E'2025-12-01 22:43:47.135648'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPEmissionBreakdownAnnualAsync', E'Get GWP Emission Breakdown Annual', E'2025-12-01 22:43:47.21378', E'2025-12-01 22:43:47.21378'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPScatterPlotAnnualAsync', E'Get GWP Scatter Plot Annual', E'2025-12-01 22:43:47.295662', E'2025-12-01 22:43:47.295662'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPMapAnnualAsync', E'Get GWP Map Annual', E'2025-12-01 22:43:47.375685', E'2025-12-01 22:43:47.375685'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetWaterConsumptionAnnualAsync', E'Get Water Consumption Annual', E'2025-12-01 22:54:33.109999', E'2025-12-01 22:54:33.109999'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetWaterConsumptionBreakdownAnnualAsync', E'Get Water Consumption Breakdown Annual', E'2025-12-01 22:54:33.187834', E'2025-12-01 22:54:33.187834'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetWaterScatterPlotAnnualAsync', E'Get Water Scatter Plot Annual', E'2025-12-01 22:54:33.265938', E'2025-12-01 22:54:33.265938'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetWaterMapAnnualAsync', E'Get Water Map Annual', E'2025-12-01 22:54:33.354869', E'2025-12-01 22:54:33.354869'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPHighlightsCombinedLifeCycleCarbonEmissionsAsync', E'Get GWP Highlights Combined Life Cycle Carbon Emissions', E'2025-12-09 15:35:12.672489', E'2025-12-09 15:35:12.672489'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Get GWP Highlights Project Wise Carbon Intensity Breakdown', E'2025-12-12 13:43:13.163018', E'2025-12-12 13:43:13.163018'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPHighlightsCumulativeLifeCycleEmissionsAsync', E'Get GWP Highlights Cumulative Life Cycle Emissions', E'2025-12-12 13:43:13.172712', E'2025-12-12 13:43:13.172712'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPHighlightsTopEmissionCategoryAsync', E'Get GWP Highlights Top Emission Category', E'2025-12-12 13:43:13.182147', E'2025-12-12 13:43:13.182147'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPHighlightsPastYearCarbonIntensityAsync', E'Get GWP Highlights Past Year Carbon Intensity', E'2025-12-12 13:43:13.191731', E'2025-12-12 13:43:13.191731'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPHighlightsEnergyConsumptionVsRenewableAsync', E'Get GWP Highlights Energy Consumption Vs Renewable', E'2025-12-12 13:43:13.201673', E'2025-12-12 13:43:13.201673'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetWholeLifeCarbonAnnualAsync', E'Get Whole Life Carbon Annual', E'2025-12-18 00:34:06.393498', E'2025-12-18 00:34:06.393498'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetEmissionBreakdownAnnualAsync', E'Get Emission Breakdown Annual', E'2025-12-18 00:34:06.483197', E'2025-12-18 00:34:06.483197'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetScatterPlotAnnualAsync', E'Get Scatter Plot Annual', E'2025-12-18 00:34:06.572844', E'2025-12-18 00:34:06.572844'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetMapAnnualAsync', E'Get Map Annual', E'2025-12-18 00:34:06.673333', E'2025-12-18 00:34:06.673333'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetGWPLifetimeWholeLifeCarbonOverviewAsync', E'Get GWP Lifetime Whole Life Carbon Overview', E'2025-12-18 11:32:12.215138', E'2025-12-18 11:32:12.215138'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetGWPLifetimeEmissionBreakdownOverviewAsync', E'Get GWP Lifetime Emission Breakdown Overview', E'2025-12-18 11:32:12.215138', E'2025-12-18 11:32:12.215138'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetGWPLifetimeScatterPlotOverviewAsync', E'Get GWP Lifetime Scatter Plot Overview', E'2025-12-18 11:32:12.215138', E'2025-12-18 11:32:12.215138'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetGWPLifetimeMapOverviewAsync', E'Get GWP Lifetime Map Overview', E'2025-12-18 11:32:12.215138', E'2025-12-18 11:32:12.215138'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetOzoneFormationCarbonIntensityAnnualAsync', E'Get Ozone formation Carbon Intensity Annual', E'2025-12-29 21:55:59.327122', E'2025-12-29 21:55:59.327122'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAnnualOzoneFormationCarbonIntensityTableAsync', E'Get Annual Ozone formation Carbon Intensity Table', E'2025-12-29 21:55:59.415725', E'2025-12-29 21:55:59.415725'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetODCarbonIntensityAnnualAsync', E'Get Ozone Depletion Carbon Intensity Annual', E'2025-12-29 21:55:59.503551', E'2025-12-29 21:55:59.503551'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAnnualODCarbonIntensityTableAsync', E'Get Annual Ozone Depletion Carbon Intensity Table', E'2025-12-29 21:55:59.582138', E'2025-12-29 21:55:59.582138'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMDCarbonIntensityAnnualAsync', E'Get Mineral depletion Carbon Intensity Annual', E'2025-12-29 21:55:59.678128', E'2025-12-29 21:55:59.678128'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAnnualMDCarbonIntensityTableAsync', E'Get Annual Mineral depletion Carbon Intensity Table', E'2025-12-29 21:55:59.768073', E'2025-12-29 21:55:59.768073');
INSERT INTO core."Permission" (module_id, permission_key, name, "createdAt", "updatedAt") VALUES
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetGWPCarbonIntensityAnnualAsync', E'Get GWP Carbon Intensity Annual', E'2025-12-29 21:55:59.847858', E'2025-12-29 21:55:59.847858'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAnnualGWPCarbonIntensityTableAsync', E'Get Annual GWP Carbon Intensity Table', E'2025-12-29 21:55:59.943255', E'2025-12-29 21:55:59.943255'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetFWUCarbonIntensityAnnualAsync', E'Get Fresh water use Carbon Intensity Annual', E'2025-12-29 21:56:00.023514', E'2025-12-29 21:56:00.023514'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAnnualFWUCarbonIntensityTableAsync', E'Get Annual Fresh water use Carbon Intensity Table', E'2025-12-29 21:56:00.123273', E'2025-12-29 21:56:00.123273'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetEutrophicationCarbonIntensityAnnualAsync', E'Get Eutrophication Carbon Intensity Annual', E'2025-12-29 21:56:00.203765', E'2025-12-29 21:56:00.203765'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAnnualEutrophicationCarbonIntensityTableAsync', E'Get Annual Eutrophication Carbon Intensity Table', E'2025-12-29 21:56:00.287609', E'2025-12-29 21:56:00.287609'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetDoNRECarbonIntensityAnnualAsync', E'Get Depletion of non-renewable energy sources Carbon Intensity Annual', E'2025-12-29 21:56:00.376321', E'2025-12-29 21:56:00.376321'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAnnualDoNRECarbonIntensityTableAsync', E'Get Annual Depletion of non-renewable energy sources Carbon Intensity Table', E'2025-12-29 21:56:00.45689', E'2025-12-29 21:56:00.45689'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAcidificationCarbonIntensityAnnualAsync', E'Get Acidification Carbon Intensity Annual', E'2025-12-29 21:56:00.534807', E'2025-12-29 21:56:00.534807'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetAnnualAcidificationCarbonIntensityTableAsync', E'Get Annual Acidification Carbon Intensity Table', E'2025-12-29 21:56:00.614374', E'2025-12-29 21:56:00.614374'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetMultiBuildingGWPCombinedImpactsLifetimeAsync', E'Get Multi Building GWP Combined Impacts Lifetime', E'2026-01-07 19:40:52.296281', E'2026-01-07 19:40:52.296281'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeGWPEmbodiedImpactsAsync', E'Get Multi Building Lifetime GWP Embodied Impacts', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeGWPLifetimeTableAsync', E'Get Multi Building Lifetime GWP Lifetime Table', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeAcidificationEmbodiedImpactsAsync', E'Get Multi Building Lifetime Acidification Embodied Impacts', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeAcidificationLifetimeTableAsync', E'Get Multi Building Lifetime Acidification Lifetime Table', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeEutrophicationEmbodiedImpactsAsync', E'Get Multi Building Lifetime Eutrophication Embodied Impacts', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeEutrophicationLifetimeTableAsync', E'Get Multi Building Lifetime Eutrophication Lifetime Table', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeOzoneFormationEmbodiedImpactsAsync', E'Get Multi Building Lifetime Ozone Formation Embodied Impacts', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeOzoneFormationLifetimeTableAsync', E'Get Multi Building Lifetime Ozone Formation Lifetime Table', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeODEmbodiedImpactsAsync', E'Get Multi Building Lifetime Ozone Depletion Embodied Impacts', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeODLifetimeTableAsync', E'Get Multi Building Lifetime Ozone Depletion Lifetime Table', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeDoNREEmbodiedImpactsAsync', E'Get Multi Building Lifetime DoNRE Embodied Impacts', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeDoNRELifetimeTableAsync', E'Get Multi Building Lifetime DoNRE Lifetime Table', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeMDEmbodiedImpactsAsync', E'Get Multi Building Lifetime Mineral Depletion Embodied Impacts', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeMDLifetimeTableAsync', E'Get Multi Building Lifetime Mineral Depletion Lifetime Table', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeFWUEmbodiedImpactsAsync', E'Get Multi Building Lifetime Fresh Water Use Embodied Impacts', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetMultiBuildingLifetimeFWULifetimeTableAsync', E'Get Multi Building Lifetime Fresh Water Use Lifetime Table', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPCarbonIntensityAnnualAsync', E'Get GWP Carbon Intensity Annual', E'2026-01-16 11:50:16.839248', E'2026-01-16 11:50:16.839248'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPCombinedImpactsHighlightsAsync', E'Get GWP Combined Impacts Highlights', E'2026-01-16 11:51:40.271266', E'2026-01-16 11:51:40.271266'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPOperationalCarbonHighlightsAsync', E'Get GWP Operational Carbon Highlights', E'2026-01-16 11:51:40.281246', E'2026-01-16 11:51:40.281246'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPEmbodiedCarbonHighlightsAsync', E'Get GWP Embodied Carbon Highlights', E'2026-01-16 11:51:40.290766', E'2026-01-16 11:51:40.290766'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPEnergyConsumptionHighlightsAsync', E'Get GWP Energy Consumption Highlights', E'2026-01-16 11:51:40.302714', E'2026-01-16 11:51:40.302714'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPWaterConsumptionHighlightsAsync', E'Get GWP Water Consumption Highlights', E'2026-01-16 11:51:40.311222', E'2026-01-16 11:51:40.311222'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetGWPWasteGenerationHighlightsAsync', E'Get GWP Waste Generation Highlights', E'2026-01-16 11:51:40.328205', E'2026-01-16 11:51:40.328205'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisAcAnnualCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Acidification Annual Carbon Emissions', E'2026-01-22 23:10:45.524032', E'2026-01-22 23:10:45.524032'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisOFAnnualCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Ozone formation (OF) Annual Carbon Emissions', E'2026-01-22 23:10:45.612026', E'2026-01-22 23:10:45.612026'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisODAnnualCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Ozone depletion (OD) Annual Carbon Emissions', E'2026-01-22 23:10:45.689932', E'2026-01-22 23:10:45.689932'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisGWPAnnualCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Global Warming Potential (GWP) Annual Carbon Emissions', E'2026-01-22 23:10:45.766419', E'2026-01-22 23:10:45.766419'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisEuAnnualCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Eutrophication Annual Carbon Emissions', E'2026-01-22 23:10:45.876897', E'2026-01-22 23:10:45.876897'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisDoNREAnnualCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Depletion of non-renewable energy sources (DoNRE) Annual Carbon Emissions', E'2026-01-22 23:10:45.974529', E'2026-01-22 23:10:45.974529'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisGWPLifetimeEmbodiedCarbonEmissionsAsync', E'Get Single Analysis GWP Lifetime Embodied Carbon Emissions', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisGWPLifetimeEmbodiedCarbonByStageAndAnalysisAsync', E'Get Single Analysis GWP Lifetime Embodied Carbon by Stage and Type of Analysis', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisAcLifetimeEmbodiedCarbonEmissionsAsync', E'Get Single Analysis Acidification Lifetime Embodied Carbon Emissions', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisAcLifetimeEmbodiedCarbonByStageAndAnalysisAsync', E'Get Single Analysis Acidification Lifetime Embodied Carbon by Stage and Type of Analysis', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisDoNRELifetimeEmbodiedCarbonEmissionsAsync', E'Get Single Analysis DoNRE Lifetime Embodied Carbon Emissions', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisDoNRELifetimeEmbodiedCarbonByStageAndAnalysisAsync', E'Get Single Analysis DoNRE Lifetime Embodied Carbon by Stage and Type of Analysis', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisEuLifetimeEmbodiedCarbonEmissionsAsync', E'Get Single Analysis Eutrophication Lifetime Embodied Carbon Emissions', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisEuLifetimeEmbodiedCarbonByStageAndAnalysisAsync', E'Get Single Analysis Eutrophication Lifetime Embodied Carbon by Stage and Type of Analysis', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisODLifetimeEmbodiedCarbonEmissionsAsync', E'Get Single Analysis OD Lifetime Embodied Carbon Emissions', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisODLifetimeEmbodiedCarbonByStageAndAnalysisAsync', E'Get Single Analysis OD Lifetime Embodied Carbon by Stage and Type of Analysis', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisOFLifetimeEmbodiedCarbonEmissionsAsync', E'Get Single Analysis OF Lifetime Embodied Carbon Emissions', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisOFLifetimeEmbodiedCarbonByStageAndAnalysisAsync', E'Get Single Analysis OF Lifetime Embodied Carbon by Stage and Type of Analysis', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisOFHighlightsEmbodiedCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Ozone formation (OF) Embodied Carbon Emissions (Highlights)', E'2026-01-27 23:59:33.206698', E'2026-01-27 23:59:33.206698'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisOFHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Get Single Analysis - Ozone formation (OF) Project Wise Carbon Intensity Breakdown (Highlights)', E'2026-01-27 23:59:33.283728', E'2026-01-27 23:59:33.283728'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisWaterYearlyWaterConsumptionAsync', E'Get Single Analysis Ã¢â‚¬â€œ Yearly Water Consumption (Annual)', E'2026-02-17 00:31:31.651796', E'2026-02-17 00:31:31.651796'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisOFHighlightsCumulativeLifeCycleEmissionsAsync', E'Get Single Analysis - Ozone formation (OF) Cumulative Life Cycle Emissions (Highlights)', E'2026-01-27 23:59:33.383154', E'2026-01-27 23:59:33.383154'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetAreaDensityWidgetAsync', E'Get Area Density Widget', E'2026-04-15 17:04:39.59', E'2026-04-15 17:04:39.59'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisOFHighlightsTopEmissionCategoryAsync', E'Get Single Analysis - Ozone formation (OF) Top Emission Categories (Highlights)', E'2026-01-27 23:59:33.467671', E'2026-01-27 23:59:33.467671'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisOFHighlightsPastYearCarbonIntensityAsync', E'Get Single Analysis - Ozone formation (OF) Past Year Carbon Intensity (Highlights)', E'2026-01-27 23:59:33.543543', E'2026-01-27 23:59:33.543543'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisOFHighlightsEnergyConsumptionVsRenewableAsync', E'Get Single Analysis - Ozone formation (OF) Past Year Energy Consumption vs Renewable Generation (Highlights)', E'2026-01-27 23:59:33.621765', E'2026-01-27 23:59:33.621765'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisODHighlightsEmbodiedCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Ozone depletion (OD) Embodied Carbon Emissions (Highlights)', E'2026-01-28 00:16:16.664245', E'2026-01-28 00:16:16.664245'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisODHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Get Single Analysis - Ozone depletion (OD) Project Wise Carbon Intensity Breakdown (Highlights)', E'2026-01-28 00:16:16.741149', E'2026-01-28 00:16:16.741149'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisODHighlightsCumulativeLifeCycleEmissionsAsync', E'Get Single Analysis - Ozone depletion (OD) Cumulative Life Cycle Emissions (Highlights)', E'2026-01-28 00:16:16.819343', E'2026-01-28 00:16:16.819343'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisODHighlightsTopEmissionCategoryAsync', E'Get Single Analysis - Ozone depletion (OD) Top Emission Categories (Highlights)', E'2026-01-28 00:16:16.898322', E'2026-01-28 00:16:16.898322'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisODHighlightsPastYearCarbonIntensityAsync', E'Get Single Analysis - Ozone depletion (OD) Past Year Carbon Intensity (Highlights)', E'2026-01-28 00:16:16.973372', E'2026-01-28 00:16:16.973372'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisODHighlightsEnergyConsumptionVsRenewableAsync', E'Get Single Analysis - Ozone depletion (OD) Past Year Energy Consumption vs Renewable Generation (Highlights)', E'2026-01-28 00:16:17.057362', E'2026-01-28 00:16:17.057362'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisGWPHighlightsEmbodiedCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Global Warming Potential (GWP) Embodied Carbon Emissions (Highlights)', E'2026-01-28 00:26:15.005335', E'2026-01-28 00:26:15.005335'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisGWPHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Get Single Analysis - Global Warming Potential (GWP) Project Wise Carbon Intensity Breakdown (Highlights)', E'2026-01-28 00:26:15.090946', E'2026-01-28 00:26:15.090946'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisGWPHighlightsCumulativeLifeCycleEmissionsAsync', E'Get Single Analysis - Global Warming Potential (GWP) Cumulative Life Cycle Emissions (Highlights)', E'2026-01-28 00:26:15.185976', E'2026-01-28 00:26:15.185976'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisGWPHighlightsTopEmissionCategoryAsync', E'Get Single Analysis - Global Warming Potential (GWP) Top Emission Categories (Highlights)', E'2026-01-28 00:26:15.262333', E'2026-01-28 00:26:15.262333'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisGWPHighlightsPastYearCarbonIntensityAsync', E'Get Single Analysis - Global Warming Potential (GWP) Past Year Carbon Intensity (Highlights)', E'2026-01-28 00:26:15.348275', E'2026-01-28 00:26:15.348275'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisGWPHighlightsEnergyConsumptionVsRenewableAsync', E'Get Single Analysis - Global Warming Potential (GWP) Past Year Energy Consumption vs Renewable Generation (Highlights)', E'2026-01-28 00:26:15.425211', E'2026-01-28 00:26:15.425211'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisEuHighlightsEmbodiedCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Eutrophication Embodied Carbon Emissions (Highlights)', E'2026-01-28 00:42:43.708338', E'2026-01-28 00:42:43.708338'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisEuHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Get Single Analysis - Eutrophication Project Wise Carbon Intensity Breakdown (Highlights)', E'2026-01-28 00:42:43.783146', E'2026-01-28 00:42:43.783146'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisEuHighlightsCumulativeLifeCycleEmissionsAsync', E'Get Single Analysis - Eutrophication Cumulative Life Cycle Emissions (Highlights)', E'2026-01-28 00:42:43.858737', E'2026-01-28 00:42:43.858737'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisEuHighlightsTopEmissionCategoryAsync', E'Get Single Analysis - Eutrophication Top Emission Categories (Highlights)', E'2026-01-28 00:42:43.933136', E'2026-01-28 00:42:43.933136'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisEuHighlightsPastYearCarbonIntensityAsync', E'Get Single Analysis - Eutrophication Past Year Carbon Intensity (Highlights)', E'2026-01-28 00:42:44.029888', E'2026-01-28 00:42:44.029888'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisEuHighlightsEnergyConsumptionVsRenewableAsync', E'Get Single Analysis - Eutrophication Past Year Energy Consumption vs Renewable Generation (Highlights)', E'2026-01-28 00:42:44.105843', E'2026-01-28 00:42:44.105843'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisDoNREHighlightsEmbodiedCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Depletion of non-renewable energy sources (DoNRE) Embodied Carbon Emissions (Highlights)', E'2026-01-28 00:58:50.095267', E'2026-01-28 00:58:50.095267'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisDoNREHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Get Single Analysis - Depletion of non-renewable energy sources (DoNRE) Project Wise Carbon Intensity Breakdown (Highlights)', E'2026-01-28 00:58:50.172163', E'2026-01-28 00:58:50.172163'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisDoNREHighlightsCumulativeLifeCycleEmissionsAsync', E'Get Single Analysis - Depletion of non-renewable energy sources (DoNRE) Cumulative Life Cycle Emissions (Highlights)', E'2026-01-28 00:58:50.246183', E'2026-01-28 00:58:50.246183'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisDoNREHighlightsTopEmissionCategoryAsync', E'Get Single Analysis - Depletion of non-renewable energy sources (DoNRE) Top Emission Categories (Highlights)', E'2026-01-28 00:58:50.329273', E'2026-01-28 00:58:50.329273'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisDoNREHighlightsPastYearCarbonIntensityAsync', E'Get Single Analysis - Depletion of non-renewable energy sources (DoNRE) Past Year Carbon Intensity (Highlights)', E'2026-01-28 00:58:50.413235', E'2026-01-28 00:58:50.413235'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisDoNREHighlightsEnergyConsumptionVsRenewableAsync', E'Get Single Analysis - Depletion of non-renewable energy sources (DoNRE) Past Year Energy Consumption vs Renewable Generation (Highlights)', E'2026-01-28 00:58:50.508271', E'2026-01-28 00:58:50.508271'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisAcHighlightsEmbodiedCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Acidification Embodied Carbon Emissions (Highlights)', E'2026-01-28 01:08:19.08125', E'2026-01-28 01:08:19.08125'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisAcHighlightsProjectCarbonIntensityBreakdownAsync', E'Get Single Analysis - Acidification Project Wise Carbon Intensity Breakdown (Highlights)', E'2026-01-28 01:08:19.157275', E'2026-01-28 01:08:19.157275'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisAcHighlightsCumulativeLifeCycleEmissionsAsync', E'Get Single Analysis - Acidification Cumulative Life Cycle Emissions (Highlights)', E'2026-01-28 01:08:19.246889', E'2026-01-28 01:08:19.246889'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisAcHighlightsTopEmissionCategoryAsync', E'Get Single Analysis - Acidification Top Emission Categories (Highlights)', E'2026-01-28 01:08:19.32334', E'2026-01-28 01:08:19.32334'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisAcHighlightsPastYearCarbonIntensityAsync', E'Get Single Analysis - Acidification Past Year Carbon Intensity (Highlights)', E'2026-01-28 01:08:19.403246', E'2026-01-28 01:08:19.403246'),
(E'44f8472f-04d0-49f8-b944-c386b71c5a4d', E'ecarbon:GetSingleAnalysisAcHighlightsEnergyConsumptionVsRenewableAsync', E'Get Single Analysis - Acidification Past Year Energy Consumption vs Renewable Generation (Highlights)', E'2026-01-28 01:08:19.481888', E'2026-01-28 01:08:19.481888'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetSingleAnalysisGWPAnnualCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Global Warming Potential (GWP) Carbon Emissions (Annual)', E'2026-02-16 17:38:05.329001', E'2026-02-16 17:38:05.329001'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisWaterPast12MonthsConsumptionAsync', E'Get Single Analysis Ã¢â‚¬â€œ Past 12 Months Water Consumption (Annual)', E'2026-02-17 00:31:31.564922', E'2026-02-17 00:31:31.564922'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisWaterAnnualWaterBreakdownAsync', E'Get Single Analysis Ã¢â‚¬â€œ Water Breakdown (Annual)', E'2026-02-17 00:31:31.729019', E'2026-02-17 00:31:31.729019'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisYearOverYearWaterConsumptionAsync', E'Get Single Analysis Ã¢â‚¬â€œ Year over Year Water Consumption (Annual)', E'2026-02-17 00:31:31.807445', E'2026-02-17 00:31:31.807445'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisGWPHighlightsOperationalCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Global Warming Potential (GWP) Operational Carbon Emissions (Highlights)', E'2026-02-17 01:13:35.328449', E'2026-02-17 01:13:35.328449'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisGWPHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Get Single Analysis - Global Warming Potential (GWP) Project Wise Carbon Intensity Breakdown (Highlights)', E'2026-02-17 01:13:35.432978', E'2026-02-17 01:13:35.432978'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisGWPHighlightsCumulativeLifeCycleEmissionsAsync', E'Get Single Analysis - Global Warming Potential (GWP) Cumulative Life Cycle Emissions (Highlights)', E'2026-02-17 01:13:35.525757', E'2026-02-17 01:13:35.525757'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisGWPHighlightsTopEmissionCategoryAsync', E'Get Single Analysis - Global Warming Potential (GWP) Top Emission Categories (Highlights)', E'2026-02-17 01:13:35.608961', E'2026-02-17 01:13:35.608961'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisGWPHighlightsPastYearCarbonIntensityAsync', E'Get Single Analysis - Global Warming Potential (GWP) Past Year Carbon Intensity (Highlights)', E'2026-02-17 01:13:35.688403', E'2026-02-17 01:13:35.688403'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisGWPHighlightsEnergyConsumptionVsRenewableAsync', E'Get Single Analysis - Global Warming Potential (GWP) Past Year Energy Consumption vs Renewable Generation (Highlights)', E'2026-02-17 01:13:35.795954', E'2026-02-17 01:13:35.795954');
INSERT INTO core."Permission" (module_id, permission_key, name, "createdAt", "updatedAt") VALUES
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisGWPAnnualCarbonEmissionsAsync', E'Get Single Analysis Ã¢â‚¬â€œ Global Warming Potential (GWP) Carbon Emissions (Annual)', E'2026-02-17 01:20:44.996754', E'2026-02-17 01:20:44.996754'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisECAnnualEnergyConsumptionIntensityAsync', E'Get Single Analysis Ã¢â‚¬â€œ Energy Consumption (Annual)', E'2026-02-17 01:20:45.109407', E'2026-02-17 01:20:45.109407'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetMultiBuildingLifetimeGWPOperationalImpactsAsync', E'Get Multi Building GWP Lifetime Operational Impacts', E'2026-02-18 15:47:06.793084', E'2026-02-18 15:47:06.793084'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetMultiBuildingLifetimeECOperationalImpactsAsync', E'Get Multi Building EC Lifetime Operational Impacts', E'2026-02-18 15:47:06.793084', E'2026-02-18 15:47:06.793084'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetMultiBuildingLifetimeWaterOperationalImpactsAsync', E'Get Multi Building Water Lifetime Operational Impacts', E'2026-02-18 15:47:06.793084', E'2026-02-18 15:47:06.793084'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetMultiBuildingLifetimeCEWOperationalImpactsAsync', E'Get Multi Building CEW Lifetime Operational Impacts', E'2026-02-18 15:47:06.793084', E'2026-02-18 15:47:06.793084'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisGWPLifetimeOperationalCarbonEmissionsAsync', E'Get Single Analysis GWP Lifetime Operational Carbon Emissions', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisGWPLifetimeOperationalCarbonByStageAndAnalysisAsync', E'Get Single Analysis GWP Lifetime OC by Stage and Type of Analysis', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisGWPHourlyCarbonIntensityAsync', E'Get Single Analysis GWP Hourly Carbon Intensity', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisGWPHourlyCarbonIntensityTableAsync', E'Get Single Analysis GWP Hourly Carbon Intensity Table', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisECLifetimeEnergyConsumptionAsync', E'Get Single Analysis EC Lifetime Energy Consumption', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisECLifetimeEnergyConsumptionByStageAndAnalysisAsync', E'Get Single Analysis EC Lifetime Energy Consumption by Stage and Type of Analysis', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisECHourlyEnergyConsumptionAsync', E'Get Single Analysis EC Hourly Energy Consumption', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisECHourlyEnergyConsumptionTableAsync', E'Get Single Analysis EC Hourly Energy Consumption Table', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisWaterLifetimeWaterConsumptionBreakdownAsync', E'Get Single Analysis Water Lifetime Water Consumption Breakdown', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisWaterLifetimeWaterConsumptionByStageAndAnalysisAsync', E'Get Single Analysis Water Lifetime Water by Stage and Type of Analysis', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisCEWLifetimeWasteBreakdownAsync', E'Get Single Analysis CEW Lifetime Waste Breakdown', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetSingleAnalysisCEWLifetimeWasteByStageAndAnalysisAsync', E'Get Single Analysis CEW Lifetime Waste by Stage and Type of Analysis', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetSingleAnalysisGWPLifetimeCombinedLifeCycleCarbonEmissionsAsync', E'Get Single Analysis GWP Lifetime Combined Life Cycle Carbon Emissions', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetSingleAnalysisGWPLifetimeLifeCycleCarbonByStageAndAnalysisTypeAsync', E'Get Single Analysis GWP Lifetime Life Cycle Carbon By Stage And Analysis Type', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetSingleAnalysisGWPHighlightsCombinedLifeCycleCarbonEmissionsAsync', E'Get Single Analysis GWP Highlights Combined Life Cycle Carbon Emissions', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetSingleAnalysisGWPHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Get Single Analysis GWP Highlights Project Wise Carbon Intensity Breakdown', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetSingleAnalysisGWPHighlightsCumulativeLifeCycleEmissionsAsync', E'Get Single Analysis GWP Highlights Cumulative Life Cycle Emissions', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetSingleAnalysisGWPHighlightsTopEmissionCategoryAsync', E'Get Single Analysis GWP Highlights Top Emission Category', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetSingleAnalysisGWPHighlightsPastYearCarbonIntensityAsync', E'Get Single Analysis GWP Highlights Past Year Carbon Intensity', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ccarbon:GetSingleAnalysisGWPHighlightsEnergyConsumptionVsRenewableAsync', E'Get Single Analysis GWP Highlights Energy Consumption Vs Renewable', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetGWPCarbonIntensityAnnualAsync', E'Get Multi Building GWP Annual Carbon Intensity', E'2026-02-18 16:24:03.23015', E'2026-02-18 16:24:03.23015'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetEnergyConsumptionIntensityAnnualAsync', E'Get Multi Building EC Annual Energy Consumption Intensity', E'2026-02-18 16:24:03.23015', E'2026-02-18 16:24:03.23015'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetWaterConsumptionIntensityAnnualAsync', E'Get Multi Building Water Annual Water Consumption Intensity', E'2026-02-18 16:24:03.23015', E'2026-02-18 16:24:03.23015'),
(E'04c75b86-1818-4835-a43b-431de25fa76b', E'ocarbon:GetCEWWasteIntensityAnnualAsync', E'Get Multi Building CEW Annual Waste Intensity', E'2026-02-18 16:24:03.23015', E'2026-02-18 16:24:03.23015'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:SearchEEFilterAsync', E'Search energy emissions filter data', E'2026-03-04 12:52:47.562493', E'2026-03-04 12:52:47.562493'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetAllEEFilterAsync', E'Get all energy emissions filter data', E'2026-03-04 12:52:47.562493', E'2026-03-04 12:52:47.562493'),
(E'01d892b9-064b-4527-b1a2-a4d6e96953ca', E'ccarbon:GetProjectsWithBuildingsAsync', E'Get Projects With Buildings', E'2026-03-11 09:18:13.440361', E'2026-03-11 09:18:13.440361'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:RevertEEFileUploadHistoryAsync', E'Revert EE File Upload History', E'2026-04-06 00:37:57.69', E'2026-04-06 00:37:57.69'),
(E'37deb808-bc75-4e95-b167-89ccdad4f7c5', E'reporting:GetPaginatedEEFileUploadHistoryAsync', E'Get Paginated EE File Upload History', E'2026-04-06 00:37:57.734', E'2026-04-06 00:37:57.734'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetElectricalUsageIndexWidgetAsync', E'Get Electrical Usage Index Widget', E'2026-04-15 17:04:39.605', E'2026-04-15 17:04:39.605'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetAreaEnergyPerformanceWidgetAsync', E'Get Area Energy Performance Widget', E'2026-04-15 17:04:39.587', E'2026-04-15 17:04:39.587'),
(E'dc1fd881-6144-4b08-9098-2f29c58ea118', E'electrical:GetAreaElectricityUseOverviewAsync', E'Get Area Electricity Use Overview', E'2026-04-15 17:04:39.359', E'2026-04-15 17:04:39.359');


--
-- Data for Name: PermissionDependency; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
-- Empty COPY block skipped for core."PermissionDependency"


--
-- Data for Name: Role; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
INSERT INTO core."Role" (id, name, "createdAt", "updatedAt") VALUES
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'Super Admin', E'2025-05-07 13:11:25.975952', E'2025-05-07 13:11:25.975952'),
(E'464a07ba-7233-445e-8345-e41721867efe', E'Admin', E'2025-05-07 13:21:38.012523', E'2025-05-07 13:21:38.012523'),
(E'f34be7d3-024c-4ba4-aba5-c06837df5744', E'User', E'2025-05-07 13:21:38.094657', E'2025-05-07 13:21:38.094657'),
(E'0fb522b7-dbae-436a-9b61-c7c7d2438b90', E'Manager', E'2025-05-07 13:21:38.176292', E'2025-05-07 13:21:38.176292');


--
-- Data for Name: RolePermission; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
INSERT INTO core."RolePermission" (role_id, permission_key, effect, "createdAt", "updatedAt") VALUES
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'space:CreateSpace', E'Allow', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'space:DeleteSpace', E'Allow', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'space:ExportSpace', E'Allow', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'space:GetSpace', E'Allow', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'space:GetTreeHierarchy', E'Allow', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'space:ListSpaceDropdown', E'Allow', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'space:UpdateSpace', E'Allow', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'space:ListSpaceAccess', E'Allow', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'space:GetSpaceAccess', E'Allow', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'space:CreateSpaceAccess', E'Allow', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'space:DeleteSpaceAccess', E'Allow', E'2025-05-07 13:14:29.977705', E'2025-05-07 13:14:29.977705'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'location:GetLocation', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'location:GetTreeHierarchy', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'location:ExportLocation', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:CreateESGReportTemplate', E'Allow', E'2025-06-20 18:07:54.531454', E'2025-06-20 18:07:54.531454'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:AddESGSectionToTemplate', E'Allow', E'2025-06-20 18:11:02.891984', E'2025-06-20 18:11:02.891984'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:DeleteESGSectionFromTemplate', E'Allow', E'2025-06-20 18:11:02.891984', E'2025-06-20 18:11:02.891984'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:ModifyESGTemplateSectionQuestions', E'Allow', E'2025-06-20 18:11:02.891984', E'2025-06-20 18:11:02.891984'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'user:DeleteUser', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'user:ListUser', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'user:GetUser', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'user:ConfigureUser', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'user:UpdateUser', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'inspection:UpdateChecklist', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'location:CreateLocation', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'location:DeleteLocation', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'location:UpdateLocation', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'role:CreateRole', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'role:DeleteRole', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'role:GetRole', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'role:ListRole', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'role:UpdateRole', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ws:Checklist', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ws:Inspection', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ws:Procurement', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ws:ResourceBooking', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ws:SparePartManagement', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ws:StoreManagement', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ws:WarrantyTracking', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ws:WorkOrder', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sparepart:CreateSparePartClassification', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sparepart:GetSparePartClassification', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sparepart:ListSparePartClassification', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sparepart:UpdateSparePartClassification', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sparepart:DeleteSparePartClassification', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sparepart:CreateSparePart', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sparepart:GetSparePart', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sparepart:ListSparePart', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sparepart:UpdateSparePart', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sparepart:DeleteSparePart', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sparepart:ExportSparePart', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sparepart:BulkImport', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:ListStoreItem', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:GetStoreItem', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:CreateStoreItem', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:UpdateStoreItem', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:DeleteStoreItem', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:ListStoreItemEvents', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:GetStoreItemEvent', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:RequestStoreItem', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:CollectStoreItem', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:ReturnStoreItem', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpdateESGReportTemplate', E'Allow', E'2025-06-20 18:11:02.891984', E'2025-06-20 18:11:02.891984'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'location:GetSite', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'location:CreateSite', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpdateESGTemplateSection', E'Allow', E'2025-06-20 18:11:02.891984', E'2025-06-20 18:11:02.891984'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:DeleteESGReportTemplate', E'Allow', E'2025-06-20 18:11:02.891984', E'2025-06-20 18:11:02.891984'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetESGReportTemplate', E'Allow', E'2025-06-20 18:11:02.891984', E'2025-06-20 18:11:02.891984'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'inspection:CreateChecklist', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'inspection:DeleteChecklist', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'inspection:GetChecklist', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'inspection:ListChecklist', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'notification:CreateNotificationGroup', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'notification:DeleteNotificationGroup', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'notification:GetNotificationGroup', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'notification:ListNotificationGroup', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'notification:UpdateNotificationGroup', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'location:DeleteSite', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'location:ListSite', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'location:UpdateSite', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:CreateStoreItemClassification', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:DeleteStoreItemClassification', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:ListStoreItemClassification', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'store:UpdateStoreItemClassification', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetESGReportTemplateSections', E'Allow', E'2025-06-20 18:11:02.891984', E'2025-06-20 18:11:02.891984'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetESGReportTemplateQuestions', E'Allow', E'2025-06-20 18:11:02.891984', E'2025-06-20 18:11:02.891984'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:CreateESGReport', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetFlowRatioAsync', E'Allow', E'2025-11-17 10:56:24.502136', E'2025-11-17 10:56:24.502136'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'workflow:GetModule', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'workflow:SaveWorkflow', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'role:GetPermissions', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'location:ListLocation', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetComparisonMeterSubMeterWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'iaq:UpdateHealthyRangeByIdAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'iaq:GetHealthyRangeByParentLocationIdAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetEfficiencySystemWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetEfficiencyComponentWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetEfficiencyVsLoadAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetHeatBalanceLoadAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetHeatBalanceWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127');
INSERT INTO core."RolePermission" (role_id, permission_key, effect, "createdAt", "updatedAt") VALUES
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetHeatBalanceSystemWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetCoolingLoadAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetCoolingLoadHeatRejectionAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetCoolingLoadProfileWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetCoolingLoadProfileSystemWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetTemperatureAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetTemperatureWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetTemperatureSystemWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetEfficiencyWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetEfficiencyAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetFlowAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetFlowWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetFlowSystemWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetConsistencyCheckAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetSystemPowerConsistencyCheckWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetSystemTemperatureConsistencyCheckWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetSystemFlowConsistencyCheckWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetConsistencyCheckWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'sjsapigw:RefreshRouteCache', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetPowerSystemWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetPowerSystemEnergyUseAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetPowerAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'chiller:GetPowerWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetComparisonMeterSubMeterWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetComparisonConsumptionAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetSmartMeterEfficiencyOverviewWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetSmartMeterAreaWiseEfficiencyWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetSmartMeterAreaWiseUsageTableAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetSmartMeterUsageAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetSmartMeterAreaWiseWaterBreakdownAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetWaterUtilityConsumptionAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetUtilityTariffAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetUtilityEfficiencyIndexAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetUtilityOperationalCostAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetUtilityConsumptionTableWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetUtilityTotalUsageCostWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:UpsertUtilityMonthlyBill', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetUtilityMonthlyBill', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetSmartMeterEfficiencyWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'water:GetSmartMeterAreaWiseUsageAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:ESGReportAnswerCreateAsync', E'Allow', E'2025-06-20 22:34:59.225307', E'2025-06-20 22:34:59.225307'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:UpsertElectricityMonthlyBill', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetUtilityMonthlyBill', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetMetersConsistencyCheckTableAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetElectricityUsageAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetElectricityUtilityConsumptionAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetElectricityTariffAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetElectricalOperationalCostAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetUtilityEnergyUseIntensityAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetUtilityConsumptionTableWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetUtilityTotalUsageCostWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetAreaElectricityUseAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetAreaElectricityBreakdownAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetAreaWiseElectricityUsageTableAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemElectricityUseOverviewAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemElectricityUseAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemElectricityBreakdownAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemAreaWiseElectricityUsageAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemAreaWiseElectricityUsageTableAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetComparisonConsumptionAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemAreaWiseLightingUsageTableAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemAreaWiseLightingUsageAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemAreaWisePlugloadUsageTableAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemAreaWisePlugloadUsageAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetAreaWiseElectricityUsageAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetAreaEnergyPerformanceOverviewWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetAreaDensityOverviewWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetElectricalEfficiencyIndexOverviewWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemElectricalEfficiencyIndexOverviewWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemElectricalUsageIntensityOverviewWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemEnergyUsageWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemPlugloadEnergyWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemPlugloadDensityWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemLightingEnergyWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetSystemLightingDensityWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetElectricalUsageIndexOverviewWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'iaq:GetHealthyRangePaginatedAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:ESGReportAnswerUpdateAsync', E'Allow', E'2025-06-20 22:34:59.319673', E'2025-06-20 22:34:59.319673'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:ESGReportAnswerGetAsync', E'Allow', E'2025-06-20 22:34:59.399576', E'2025-06-20 22:34:59.399576'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetTenantsOfBuildingAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetLandlordTotalConsumptionAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetTenantTotalConsumptionAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetYearlyElectricityUsageBreakdownAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetPremiseConsumptionAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetTopTwentyTenantsConsumptionAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetTenantMonthlyConsumptionReadingAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'iaq:CreateHealthyRangeAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'iaq:DeleteHealthyRangeByIdAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'gas:GetUtilityConsumptionTableWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'gas:GetGasUtilityConsumptionAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'gas:GetUtilityOperationalCostAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'gas:GetUtilityTariffAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'gas:GetUtilityWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'gas:GetGasMonthlyBillAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'gas:UpsertGasMonthlyBillAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'waste:GetTotalWasteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'waste:GetWasteByCategoryAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'waste:GetRecycledVSCollectedAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'waste:GetWasteRecordAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'waste:GetWasteRecordBreakdownAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127');
INSERT INTO core."RolePermission" (role_id, permission_key, effect, "createdAt", "updatedAt") VALUES
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'waste:InsertMonthlyWasteRecordAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'waste:InsertMonthlyWasteRecordFromExcelAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'iaq:GetHealthyRangeByIdAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'printer:GetTotalUsageWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'printer:GetTotalCostWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'printer:GetPrinterUsageAndCostAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'printer:GetPrinterUsageAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'printer:UploadMonthlyPrinterUsageAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'printer:UploadMonthlyPrinterUsageFromExcelAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'printer:GetPrinterUsageBreakdownAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'waste:GetFormTemplateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'printer:GetFormTemplateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'iaq:GetWidgetOverviewAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'iaq:GetSeriesOverviewAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'iaq:GetSeriesAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'iaq:GetSeriesStatisticsWidgetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'iaq:GetLocationWiseIAQDataAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationGetPaginatedAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualMetaDataTemplateCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualMetaDataTemplateDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualMetaDataTemplateGetByIdAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualMetaDataTemplateGetPaginatedAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualMetaDataTemplateUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'datagw:ChillerInsertAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:ESGReportQuestionsCreateAsync', E'Allow', E'2025-06-20 23:29:46.075135', E'2025-06-20 23:29:46.075135'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:ESGReportQuestionsUpdateAsync', E'Allow', E'2025-06-20 23:29:46.164419', E'2025-06-20 23:29:46.164419'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:ESGReportQuestionsDeleteAsync', E'Allow', E'2025-06-20 23:29:46.251906', E'2025-06-20 23:29:46.251906'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'datagw:ElectricalInsertAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'datagw:GasInsertAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'datagw:IaqInsertAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'datagw:PrinterInsertAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'datagw:WasteInsertAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'datagw:WaterInsertAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:APIGWDeleteRouteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:APIGWGetAllRouteWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:APIGWUpdateRouteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationAddFormTemplateMetaDataAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationDeleteFormTemplateMetaDataAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationGetFormTemplateByIdentifierAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationDeleteBillTemplateMetaDataAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationGetBillTemplateByIdentifierAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationAddSeriesFilterMetaDataAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:APIGWGetAllRouteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:APIGWGetAllHostAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:APIGWCreateHostAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:APIGWDeleteHostAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:APIGWGetAllHostWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:APIGWGetHostAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:APIGWUpdateHostAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:APIGWCreateRouteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:APIGWGetRouteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:ESGReportQuestionsGetAsync', E'Allow', E'2025-06-20 23:29:46.35632', E'2025-06-20 23:29:46.35632'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:ESGReportQuestionsGetAllAsync', E'Allow', E'2025-06-20 23:29:46.744039', E'2025-06-20 23:29:46.744039'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:ESGReportQuestionsGetAllWithPaginationAsync', E'Allow', E'2025-06-20 23:29:46.833844', E'2025-06-20 23:29:46.833844'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetESGReportsWithPagination', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetAllESGReports', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:DeleteESGReport', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpdateESGReport', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetESGReport', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:CreateESGReportFromTemplate', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpdateSectionForESGReport', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetESGReportSectionQuestions', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:ModifyESGReportSectionQuestions', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:GFADeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:GFAGetByIdAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:GFAGetByLocationIdAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:GFAGetPaginatedAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:UnitConversionCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:UnitConversionDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:UnitConversionGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:UnitConversionGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:UnitConversionGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:UnitConversionUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:StatusDefinitionCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:StatusDefinitionDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:StatusDefinitionGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:StatusDefinitionGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:StatusDefinitionGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:StatusDefinitionUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:SystemRateCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:SystemRateDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:SystemRateGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:SystemRateGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:SystemRateUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationDeleteSeriesFilterMetaDataAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationGetSeriesFilterByIdentifierAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationAddPerformanceMatrixMetaDataAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationDeletePerformanceMatrixMetaDataAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationGetPerformanceMatrixByIdentifierAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationAddSeriesConfigurationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationDeleteSeriesConfigurationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationGetSeriesConfigurationByIdAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationGetByIdentifierAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationAddBillTemplateMetaDataAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'viconfig:UIVisualConfigurationCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetSectionsOfESGReport', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:DeleteSectionFromESGReport', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431');
INSERT INTO core."RolePermission" (role_id, permission_key, effect, "createdAt", "updatedAt") VALUES
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:AddSectionToESGReport', E'Allow', E'2025-06-24 01:44:54.574431', E'2025-06-24 01:44:54.574431'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:CreateESGReportAnswerTemplateAsync', E'Allow', E'2025-07-18 13:14:52.231998', E'2025-07-18 13:14:52.231998'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpdateESGReportAnswerTemplateAsync', E'Allow', E'2025-07-18 13:14:52.36373', E'2025-07-18 13:14:52.36373'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:DeleteESGReportAnswerTemplateAsync', E'Allow', E'2025-07-18 13:14:52.48559', E'2025-07-18 13:14:52.48559'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetByIdESGReportAnswerTemplateAsync', E'Allow', E'2025-07-18 13:14:52.571676', E'2025-07-18 13:14:52.571676'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpsertESGProjectInformationFromExcel', E'Allow', E'2025-05-21 09:23:37.337038', E'2025-05-21 09:23:37.337038'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetESGReportQuestionCharts', E'Allow', E'2025-06-24 09:58:21.072108', E'2025-06-24 09:58:21.072108'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:ModifyESGQuestionCharts', E'Allow', E'2025-06-24 09:58:21.072108', E'2025-06-24 09:58:21.072108'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetPaginatedESGReportCharts', E'Allow', E'2025-06-24 09:58:21.072108', E'2025-06-24 09:58:21.072108'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetESGReportChart', E'Allow', E'2025-06-24 09:58:21.072108', E'2025-06-24 09:58:21.072108'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:DeleteESGReportChart', E'Allow', E'2025-06-24 09:58:21.072108', E'2025-06-24 09:58:21.072108'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpdateESGReportChart', E'Allow', E'2025-06-24 09:58:21.072108', E'2025-06-24 09:58:21.072108'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:CreateESGReportChart', E'Allow', E'2025-06-24 09:58:21.072108', E'2025-06-24 09:58:21.072108'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetByQuestionTypeESGReportAnswerTemplateAsync', E'Allow', E'2025-07-18 13:14:52.663778', E'2025-07-18 13:14:52.663778'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetAllWithPaginationESGReportAnswerTemplateAsync', E'Allow', E'2025-07-18 13:14:52.749643', E'2025-07-18 13:14:52.749643'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataFieldUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:CreateESGReportQuestionAnswerTopicAsync', E'Allow', E'2025-07-18 13:14:52.847538', E'2025-07-18 13:14:52.847538'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpdateESGReportQuestionAnswerTopicAsync', E'Allow', E'2025-07-18 13:14:52.933423', E'2025-07-18 13:14:52.933423'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:DeleteESGReportQuestionAnswerTopicAsync', E'Allow', E'2025-07-18 13:14:53.019479', E'2025-07-18 13:14:53.019479'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetByIdESGReportQuestionAnswerTopicAsync', E'Allow', E'2025-07-18 13:14:53.105652', E'2025-07-18 13:14:53.105652'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetByQuestionTypeESGReportQuestionAnswerTopicAsync', E'Allow', E'2025-07-18 13:14:53.191503', E'2025-07-18 13:14:53.191503'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetAllWithPaginationESGReportQuestionAnswerTopicAsync', E'Allow', E'2025-07-18 13:14:53.27776', E'2025-07-18 13:14:53.27776'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:CreateESGReportTemplateFromReport', E'Allow', E'2025-08-07 09:55:15.34017', E'2025-08-07 09:55:15.34017'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetESGEmissionFactorsAsync', E'Allow', E'2025-08-20 15:29:17.454294', E'2025-08-20 15:29:17.454294'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetAllWithPaginationESGEmissionFactorsAsync', E'Allow', E'2025-08-20 15:29:17.54874', E'2025-08-20 15:29:17.54874'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:CreateESGEmissionFactorsAsync', E'Allow', E'2025-08-20 15:29:17.63379', E'2025-08-20 15:29:17.63379'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpdateESGEmissionFactorsAsync', E'Allow', E'2025-08-20 15:29:17.725913', E'2025-08-20 15:29:17.725913'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:DeleteESGEmissionFactorsAsync', E'Allow', E'2025-08-20 15:29:17.860351', E'2025-08-20 15:29:17.860351'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetESGEmissionFactorsByIdAsync', E'Allow', E'2025-08-20 15:29:17.96826', E'2025-08-20 15:29:17.96826'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetElectricityCostBreakdown', E'Allow', E'2025-10-16 16:01:13.886199', E'2025-10-16 16:01:13.886199'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetGWPLifetimeEmbodiedCarbonOverviewAsync', E'Allow', E'2025-11-14 15:21:47.788613', E'2025-11-14 15:21:47.788613'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetGWPLifetimeEmissionBreakdownOverviewAsync', E'Allow', E'2025-11-14 15:21:47.788613', E'2025-11-14 15:21:47.788613'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetGWPLifetimeScatterPlotOverviewAsync', E'Allow', E'2025-11-14 15:21:47.788613', E'2025-11-14 15:21:47.788613'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:GFACreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:GFAGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:GFAUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:PerformanceMatrixSetupCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:PerformanceMatrixSetupDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:PerformanceMatrixSetupGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetGWPLifetimeMapOverviewAsync', E'Allow', E'2025-11-14 15:21:47.788613', E'2025-11-14 15:21:47.788613'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetODLifetimeEmbodiedCarbonOverviewAsync', E'Allow', E'2025-11-14 16:06:52.701887', E'2025-11-14 16:06:52.701887'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetODLifetimeEmissionBreakdownOverviewAsync', E'Allow', E'2025-11-14 16:06:52.701887', E'2025-11-14 16:06:52.701887'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetODLifetimeScatterPlotOverviewAsync', E'Allow', E'2025-11-14 16:06:52.701887', E'2025-11-14 16:06:52.701887'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetODLifetimeMapOverviewAsync', E'Allow', E'2025-11-14 16:06:52.701887', E'2025-11-14 16:06:52.701887'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetEmbodiedCarbonAnnualAsync', E'Allow', E'2025-11-14 17:44:21.553773', E'2025-11-14 17:44:21.553773'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetEmissionBreakdownAnnualAsync', E'Allow', E'2025-11-14 17:44:21.729684', E'2025-11-14 17:44:21.729684'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetScatterPlotAnnualAsync', E'Allow', E'2025-11-14 17:44:21.819776', E'2025-11-14 17:44:21.819776'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMapAnnualAsync', E'Allow', E'2025-11-14 17:44:21.893867', E'2025-11-14 17:44:21.893867'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetODEmbodiedCarbonAnnualAsync', E'Allow', E'2025-11-14 18:40:56.453682', E'2025-11-14 18:40:56.453682'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetODEmissionBreakdownAnnualAsync', E'Allow', E'2025-11-14 18:40:56.613659', E'2025-11-14 18:40:56.613659'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetODScatterPlotAnnualAsync', E'Allow', E'2025-11-14 18:40:56.70362', E'2025-11-14 18:40:56.70362'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:PerformanceMatrixCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:PerformanceMatrixDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:PerformanceMatrixGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:PerformanceMatrixGetByIdAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:PerformanceMatrixGetPaginatedAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:PerformanceMatrixUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:BaselineCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:BaselineDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:BaselineGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:BaselineGetByIdAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:BaselineGetPaginatedAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:BaselineUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:PerformanceMatrixSetupGetByIdAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:PerformanceMatrixSetupGetPaginatedAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'smartconfig:PerformanceMatrixSetupUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetODMapAnnualAsync', E'Allow', E'2025-11-14 18:40:56.787568', E'2025-11-14 18:40:56.787568'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetGWPHighlightsEmbodiedCarbonEmissionsAsync', E'Allow', E'2025-11-18 23:44:10.49393', E'2025-11-18 23:44:10.49393'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetGWPHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Allow', E'2025-11-18 23:44:10.51055', E'2025-11-18 23:44:10.51055'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetGWPHighlightsCumulativeLifeCycleEmissionsAsync', E'Allow', E'2025-11-18 23:44:10.519904', E'2025-11-18 23:44:10.519904'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetGWPHighlightsTopEmissionCategoriesAsync', E'Allow', E'2025-11-18 23:44:10.53117', E'2025-11-18 23:44:10.53117'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:LandlordTenantGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:LandlordTenantUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:AssetDataPointCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:AssetDataPointDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:AssetDataPointGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:AssetDataPointGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:AssetDataPointGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:AssetDataPointUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataPointCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataPointDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataPointGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataPointGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataPointUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:ValueUnitCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:ValueUnitDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:ValueUnitGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:ValueUnitGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:ValueUnitGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:ValueUnitUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SJSModuleGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SJSModuleGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataFieldCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataFieldDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataFieldGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataFieldGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataFieldGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataObjectCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataObjectDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataObjectGetAllAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127');
INSERT INTO core."RolePermission" (role_id, permission_key, effect, "createdAt", "updatedAt") VALUES
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SystemDeviceAssetDatapointCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SystemDeviceAssetDatapointDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SystemDeviceAssetDatapointGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SystemDeviceAssetDatapointGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SystemDeviceAssetDatapointUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DeviceSystemCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DeviceSystemDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DeviceSystemGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataPointGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SJSModuleGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SJSModuleUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SJSEnumsGetAllSJSCustomEnumsAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SJSEnumsGetEnumListByNameAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SubAssetDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SubAssetGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SubAssetGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SubAssetUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataCategoryCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataCategoryDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataCategoryGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataCategoryGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataCategoryUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SubAssetCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DeviceSystemGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DeviceSystemUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:LandlordTenantAssetDatapointCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:LandlordTenantAssetDatapointDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:LandlordTenantAssetDatapointGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:LandlordTenantAssetDatapointGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:LandlordTenantAssetDatapointUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:LandlordTenantCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:LandlordTenantDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:LandlordTenantGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataObjectGetAllWithPaginationAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataObjectGetAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:DataObjectUpdateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SJSModuleCreateAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'coresysconfig:SJSModuleDeleteAsync', E'Allow', E'2025-05-07 13:47:18.087127', E'2025-05-07 13:47:18.087127'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpsertESGEmbodiedCarbonDataFromExcel', E'Allow', E'2025-05-29 14:59:50.459567', E'2025-05-29 14:59:50.459567'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpsertESGWasteDataFromExcel', E'Allow', E'2025-06-23 04:35:15.995083', E'2025-06-23 04:35:15.995083'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpsertESGWaterDataFromExcel', E'Allow', E'2025-06-23 04:35:15.995083', E'2025-06-23 04:35:15.995083'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetTotalWholeLifecycleImpactWidgetAsync', E'Allow', E'2025-05-26 13:10:39.2556', E'2025-05-26 13:10:39.2556'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetWholeLifecycleImpactSeriesAsync', E'Allow', E'2025-05-26 13:10:39.179906', E'2025-05-26 13:10:39.179906'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'inspection:ListInspection', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'inspection:GetInspection', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'inspection:UpdateInspection', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'inspection:DeleteInspection', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'inspection:RunInspection', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'inspection:CreateInspection', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:ImportAsset', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:ExportAsset', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:DeleteAsset', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:UpdateAsset', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:CreateAsset', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:GetAsset', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:ListAssetDropdown', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:ListAsset', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:DeleteAssetClassification', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:UpdateAssetClassification', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:CreateAssetClassification', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:GetAssetClassification', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:ListAssetClassificationDropdown', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:DeleteAssetDataPoint', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:UpdateAssetDataPoint', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:CreateAssetDataPoint', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:GetAssetDataPoint', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:ListAssetDataPoint', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:DeleteAssetDataPointName', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:UpdateAssetDataPointName', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:CreateAssetDataPointName', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:GetAssetDataPointName', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:ListAssetDataPointNameDropdown', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:ListAssetDataPointName', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:UploadAssetDocumentFile', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:DeleteAssetDocumentFile', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:DeleteAssetDocumentGroup', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:UpdateAssetDocumentGroup', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:CreateAssetDocumentGroup', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:GetAssetDocumentGroup', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:ListAssetDocumentGroupDropdown', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:ListAssetDocumentGroup', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:DeleteAssetRelationship', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:CreateAssetRelationship', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:GetAssetRelationship', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:ListAssetRelationship', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:UntagAssetDocumentation', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'asset:TagAssetDocumentation', E'Allow', E'2025-06-03 13:50:53.713737', E'2025-06-03 13:50:53.713737'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetTotalSiteEnergyUsageWidgetAsync', E'Allow', E'2025-05-25 17:33:25.741349', E'2025-05-25 17:33:25.741349'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSiteEnergyUsageSeriesAsync', E'Allow', E'2025-05-25 17:33:25.656539', E'2025-05-25 17:33:25.656539'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:UpsertESGOperationalEnergyDataFromExcel', E'Allow', E'2025-06-23 04:35:15.995083', E'2025-06-23 04:35:15.995083'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:DownloadESGReportPDF', E'Allow', E'2025-06-26 02:39:27.349936', E'2025-06-26 02:39:27.349936'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:DownloadESGReportDOCX', E'Allow', E'2025-06-26 02:39:27.349936', E'2025-06-26 02:39:27.349936'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetGWPHighlightsPastYearCarbonIntensityAsync', E'Allow', E'2025-11-18 23:44:10.540946', E'2025-11-18 23:44:10.540946'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetGWPHighlightsPastYearEnergyConsumptionVsRenewableAsync', E'Allow', E'2025-11-18 23:44:10.552427', E'2025-11-18 23:44:10.552427'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAcidificationLifetimeEmbodiedCarbonOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAcidificationLifetimeEmissionBreakdownOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAcidificationLifetimeScatterPlotOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAcidificationLifetimeMapOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetEutrophicationLifetimeEmbodiedCarbonOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetEutrophicationLifetimeEmissionBreakdownOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145');
INSERT INTO core."RolePermission" (role_id, permission_key, effect, "createdAt", "updatedAt") VALUES
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetEutrophicationLifetimeScatterPlotOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetEutrophicationLifetimeMapOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetOFLifetimeEmbodiedCarbonOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetOFLifetimeEmissionBreakdownOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetOFLifetimeScatterPlotOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetOFLifetimeMapOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetDoNRELifetimeEmbodiedCarbonOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetDoNRELifetimeEmissionBreakdownOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetDoNRELifetimeScatterPlotOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetDoNRELifetimeMapOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMDLifetimeEmbodiedCarbonOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMDLifetimeEmissionBreakdownOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMDLifetimeScatterPlotOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMDLifetimeMapOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetFWULifetimeEmbodiedCarbonOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetFWULifetimeEmissionBreakdownOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetFWULifetimeScatterPlotOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetFWULifetimeMapOverviewAsync', E'Allow', E'2025-11-19 13:43:36.859145', E'2025-11-19 13:43:36.859145'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAcEmbodiedCarbonAnnualAsync', E'Allow', E'2025-11-19 23:12:02.176982', E'2025-11-19 23:12:02.176982'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAcEmissionBreakdownAnnualAsync', E'Allow', E'2025-11-19 23:12:02.256366', E'2025-11-19 23:12:02.256366'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAcScatterPlotAnnualAsync', E'Allow', E'2025-11-19 23:12:02.377097', E'2025-11-19 23:12:02.377097'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAcMapAnnualAsync', E'Allow', E'2025-11-19 23:12:02.452016', E'2025-11-19 23:12:02.452016'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetDoNREEmbodiedCarbonAnnualAsync', E'Allow', E'2025-11-19 23:23:27.036997', E'2025-11-19 23:23:27.036997'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetDoNREEmissionBreakdownAnnualAsync', E'Allow', E'2025-11-19 23:23:27.197968', E'2025-11-19 23:23:27.197968'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetDoNREScatterPlotAnnualAsync', E'Allow', E'2025-11-19 23:23:27.308338', E'2025-11-19 23:23:27.308338'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetDoNREMapAnnualAsync', E'Allow', E'2025-11-19 23:23:27.381831', E'2025-11-19 23:23:27.381831'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetEuEmbodiedCarbonAnnualAsync', E'Allow', E'2025-11-19 23:29:21.645055', E'2025-11-19 23:29:21.645055'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetEuEmissionBreakdownAnnualAsync', E'Allow', E'2025-11-19 23:29:21.777159', E'2025-11-19 23:29:21.777159'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetEuScatterPlotAnnualAsync', E'Allow', E'2025-11-19 23:29:21.87503', E'2025-11-19 23:29:21.87503'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetEuMapAnnualAsync', E'Allow', E'2025-11-19 23:29:21.949134', E'2025-11-19 23:29:21.949134'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetFWUEmbodiedCarbonAnnualAsync', E'Allow', E'2025-11-19 23:35:33.737178', E'2025-11-19 23:35:33.737178'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetFWUEmissionBreakdownAnnualAsync', E'Allow', E'2025-11-19 23:35:33.877077', E'2025-11-19 23:35:33.877077'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetFWUScatterPlotAnnualAsync', E'Allow', E'2025-11-19 23:35:33.956899', E'2025-11-19 23:35:33.956899'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetFWUMapAnnualAsync', E'Allow', E'2025-11-19 23:35:34.042965', E'2025-11-19 23:35:34.042965'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMDEmbodiedCarbonAnnualAsync', E'Allow', E'2025-11-19 23:40:56.525028', E'2025-11-19 23:40:56.525028'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMDEmissionBreakdownAnnualAsync', E'Allow', E'2025-11-19 23:40:56.598071', E'2025-11-19 23:40:56.598071'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMDScatterPlotAnnualAsync', E'Allow', E'2025-11-19 23:40:56.718218', E'2025-11-19 23:40:56.718218'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMDMapAnnualAsync', E'Allow', E'2025-11-19 23:40:56.797107', E'2025-11-19 23:40:56.797107'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetOFEmbodiedCarbonAnnualAsync', E'Allow', E'2025-11-19 23:47:16.916968', E'2025-11-19 23:47:16.916968'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetOFEmissionBreakdownAnnualAsync', E'Allow', E'2025-11-19 23:47:16.991966', E'2025-11-19 23:47:16.991966'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetOFScatterPlotAnnualAsync', E'Allow', E'2025-11-19 23:47:17.116964', E'2025-11-19 23:47:17.116964'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetOFMapAnnualAsync', E'Allow', E'2025-11-19 23:47:17.191002', E'2025-11-19 23:47:17.191002'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPHighlightsCumulativeLifeCycleEmissionsAsync', E'Allow', E'2025-11-28 18:08:34.788067', E'2025-11-28 18:08:34.788067'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPHighlightsTopEmissionCategoryAsync', E'Allow', E'2025-11-28 18:08:34.799483', E'2025-11-28 18:08:34.799483'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPHighlightsPastYearCarbonIntensityAsync', E'Allow', E'2025-11-28 18:08:34.811215', E'2025-11-28 18:08:34.811215'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPHighlightsPastYearEnergyConsumptionVsRenewableAsync', E'Allow', E'2025-11-28 18:08:34.827704', E'2025-11-28 18:08:34.827704'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetWholeLifeCarbonAnnualAsync', E'Allow', E'2025-12-18 00:34:09.502828', E'2025-12-18 00:34:09.502828'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPHighlightsOperationalCarbonEmissionsAsync', E'Allow', E'2025-11-28 18:07:45.951691', E'2025-11-28 18:07:45.951691'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetEmissionBreakdownAnnualAsync', E'Allow', E'2025-12-18 00:34:09.598529', E'2025-12-18 00:34:09.598529'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Allow', E'2025-11-28 18:08:34.774725', E'2025-11-28 18:08:34.774725'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPLifetimeOperationalCarbonOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPLifetimeEmissionBreakdownOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPLifetimeScatterPlotOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPLifetimeMapOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetECLifetimeEnergyConsumptionOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetECLifetimeEmissionBreakdownOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetECLifetimeScatterPlotOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetECLifetimeMapOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetWaterLifetimeConsumptionOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetWaterLifetimeConsumptionBreakdownOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetWaterLifetimeScatterPlotOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetWaterLifetimeMapOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetCEWLifetimeWasteGenerationOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetCEWLifetimeWasteGenerationBreakdownOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetCEWLifetimeWasteScatterPlotOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetCEWLifetimeWasteMapOverviewAsync', E'Allow', E'2025-12-01 15:57:07.321312', E'2025-12-01 15:57:07.321312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetCEWWasteGenerationAnnualAsync', E'Allow', E'2025-12-01 22:07:57.396995', E'2025-12-01 22:07:57.396995'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetWasteGenerationBreakdownAnnualAsync', E'Allow', E'2025-12-01 22:07:57.480321', E'2025-12-01 22:07:57.480321'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetWasteScatterPlotAnnualAsync', E'Allow', E'2025-12-01 22:07:57.65982', E'2025-12-01 22:07:57.65982'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetWasteMapAnnualAsync', E'Allow', E'2025-12-01 22:07:57.836659', E'2025-12-01 22:07:57.836659'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetEnergyConsumptionAnnualAsync', E'Allow', E'2025-12-01 22:30:21.936618', E'2025-12-01 22:30:21.936618'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetEnergyConsumptionBreakdownAnnualAsync', E'Allow', E'2025-12-01 22:30:22.013574', E'2025-12-01 22:30:22.013574'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetECScatterPlotAnnualAsync', E'Allow', E'2025-12-01 22:30:22.099045', E'2025-12-01 22:30:22.099045'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetECMapAnnualAsync', E'Allow', E'2025-12-01 22:30:22.176542', E'2025-12-01 22:30:22.176542'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPOperationalCarbonAnnualAsync', E'Allow', E'2025-12-01 22:43:49.927438', E'2025-12-01 22:43:49.927438'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPEmissionBreakdownAnnualAsync', E'Allow', E'2025-12-01 22:43:50.269449', E'2025-12-01 22:43:50.269449'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPScatterPlotAnnualAsync', E'Allow', E'2025-12-01 22:43:50.346437', E'2025-12-01 22:43:50.346437'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPMapAnnualAsync', E'Allow', E'2025-12-01 22:43:50.4245', E'2025-12-01 22:43:50.4245'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetWaterConsumptionAnnualAsync', E'Allow', E'2025-12-01 22:54:40.369839', E'2025-12-01 22:54:40.369839'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetWaterConsumptionBreakdownAnnualAsync', E'Allow', E'2025-12-01 22:54:40.464452', E'2025-12-01 22:54:40.464452'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetWaterScatterPlotAnnualAsync', E'Allow', E'2025-12-01 22:54:40.609291', E'2025-12-01 22:54:40.609291'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetWaterMapAnnualAsync', E'Allow', E'2025-12-01 22:54:40.707398', E'2025-12-01 22:54:40.707398'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPHighlightsCombinedLifeCycleCarbonEmissionsAsync', E'Allow', E'2025-12-09 15:35:42.755729', E'2025-12-09 15:35:42.755729'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Allow', E'2025-12-12 13:43:50.352187', E'2025-12-12 13:43:50.352187'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPHighlightsCumulativeLifeCycleEmissionsAsync', E'Allow', E'2025-12-12 13:43:50.364181', E'2025-12-12 13:43:50.364181'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPHighlightsTopEmissionCategoryAsync', E'Allow', E'2025-12-12 13:43:50.379187', E'2025-12-12 13:43:50.379187'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPHighlightsPastYearCarbonIntensityAsync', E'Allow', E'2025-12-12 13:43:50.38765', E'2025-12-12 13:43:50.38765'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPHighlightsEnergyConsumptionVsRenewableAsync', E'Allow', E'2025-12-12 13:44:32.643227', E'2025-12-12 13:44:32.643227'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetScatterPlotAnnualAsync', E'Allow', E'2025-12-18 00:34:09.753428', E'2025-12-18 00:34:09.753428'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetMapAnnualAsync', E'Allow', E'2025-12-18 00:34:09.867898', E'2025-12-18 00:34:09.867898'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPLifetimeWholeLifeCarbonOverviewAsync', E'Allow', E'2025-12-18 11:32:12.215138', E'2025-12-18 11:32:12.215138'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPLifetimeEmissionBreakdownOverviewAsync', E'Allow', E'2025-12-18 11:32:12.215138', E'2025-12-18 11:32:12.215138'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPLifetimeScatterPlotOverviewAsync', E'Allow', E'2025-12-18 11:32:12.215138', E'2025-12-18 11:32:12.215138'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPLifetimeMapOverviewAsync', E'Allow', E'2025-12-18 11:32:12.215138', E'2025-12-18 11:32:12.215138'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetOzoneFormationCarbonIntensityAnnualAsync', E'Allow', E'2025-12-29 21:56:04.758899', E'2025-12-29 21:56:04.758899'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAnnualOzoneFormationCarbonIntensityTableAsync', E'Allow', E'2025-12-29 21:56:04.840837', E'2025-12-29 21:56:04.840837'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetODCarbonIntensityAnnualAsync', E'Allow', E'2025-12-29 21:56:04.920686', E'2025-12-29 21:56:04.920686'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAnnualODCarbonIntensityTableAsync', E'Allow', E'2025-12-29 21:56:05.039227', E'2025-12-29 21:56:05.039227'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMDCarbonIntensityAnnualAsync', E'Allow', E'2025-12-29 21:56:05.126753', E'2025-12-29 21:56:05.126753'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAnnualMDCarbonIntensityTableAsync', E'Allow', E'2025-12-29 21:56:05.199357', E'2025-12-29 21:56:05.199357');
INSERT INTO core."RolePermission" (role_id, permission_key, effect, "createdAt", "updatedAt") VALUES
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetGWPCarbonIntensityAnnualAsync', E'Allow', E'2025-12-29 21:56:05.279925', E'2025-12-29 21:56:05.279925'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAnnualGWPCarbonIntensityTableAsync', E'Allow', E'2025-12-29 21:56:05.379348', E'2025-12-29 21:56:05.379348'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetFWUCarbonIntensityAnnualAsync', E'Allow', E'2025-12-29 21:56:05.479174', E'2025-12-29 21:56:05.479174'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAnnualFWUCarbonIntensityTableAsync', E'Allow', E'2025-12-29 21:56:05.571311', E'2025-12-29 21:56:05.571311'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetEutrophicationCarbonIntensityAnnualAsync', E'Allow', E'2025-12-29 21:56:05.672949', E'2025-12-29 21:56:05.672949'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAnnualEutrophicationCarbonIntensityTableAsync', E'Allow', E'2025-12-29 21:56:05.755193', E'2025-12-29 21:56:05.755193'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetDoNRECarbonIntensityAnnualAsync', E'Allow', E'2025-12-29 21:56:05.840621', E'2025-12-29 21:56:05.840621'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAnnualDoNRECarbonIntensityTableAsync', E'Allow', E'2025-12-29 21:56:05.920747', E'2025-12-29 21:56:05.920747'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAcidificationCarbonIntensityAnnualAsync', E'Allow', E'2025-12-29 21:56:06.026838', E'2025-12-29 21:56:06.026838'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetAnnualAcidificationCarbonIntensityTableAsync', E'Allow', E'2025-12-29 21:56:06.115048', E'2025-12-29 21:56:06.115048'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetMultiBuildingGWPCombinedImpactsLifetimeAsync', E'Allow', E'2026-01-07 19:40:52.296281', E'2026-01-07 19:40:52.296281'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeGWPEmbodiedImpactsAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeGWPLifetimeTableAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeAcidificationEmbodiedImpactsAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeAcidificationLifetimeTableAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeEutrophicationEmbodiedImpactsAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeEutrophicationLifetimeTableAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeOzoneFormationEmbodiedImpactsAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeOzoneFormationLifetimeTableAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeODEmbodiedImpactsAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeODLifetimeTableAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeDoNREEmbodiedImpactsAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeDoNRELifetimeTableAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeMDEmbodiedImpactsAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeMDLifetimeTableAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeFWUEmbodiedImpactsAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetMultiBuildingLifetimeFWULifetimeTableAsync', E'Allow', E'2026-01-14 14:42:15.169109', E'2026-01-14 14:42:15.169109'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPCarbonIntensityAnnualAsync', E'Allow', E'2026-01-16 11:52:28.190985', E'2026-01-16 11:52:28.190985'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPCombinedImpactsHighlightsAsync', E'Allow', E'2026-01-16 11:52:28.201483', E'2026-01-16 11:52:28.201483'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPOperationalCarbonHighlightsAsync', E'Allow', E'2026-01-16 11:52:28.213488', E'2026-01-16 11:52:28.213488'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPEmbodiedCarbonHighlightsAsync', E'Allow', E'2026-01-16 11:52:28.224983', E'2026-01-16 11:52:28.224983'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPEnergyConsumptionHighlightsAsync', E'Allow', E'2026-01-16 11:52:28.234268', E'2026-01-16 11:52:28.234268'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPWaterConsumptionHighlightsAsync', E'Allow', E'2026-01-16 11:52:28.244502', E'2026-01-16 11:52:28.244502'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetGWPWasteGenerationHighlightsAsync', E'Allow', E'2026-01-16 11:52:28.256985', E'2026-01-16 11:52:28.256985'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisAcAnnualCarbonEmissionsAsync', E'Allow', E'2026-01-22 23:10:49.703621', E'2026-01-22 23:10:49.703621'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisOFAnnualCarbonEmissionsAsync', E'Allow', E'2026-01-22 23:10:49.78062', E'2026-01-22 23:10:49.78062'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisODAnnualCarbonEmissionsAsync', E'Allow', E'2026-01-22 23:10:49.923651', E'2026-01-22 23:10:49.923651'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisGWPAnnualCarbonEmissionsAsync', E'Allow', E'2026-01-22 23:10:50.031402', E'2026-01-22 23:10:50.031402'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisEuAnnualCarbonEmissionsAsync', E'Allow', E'2026-01-22 23:10:50.10763', E'2026-01-22 23:10:50.10763'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisDoNREAnnualCarbonEmissionsAsync', E'Allow', E'2026-01-22 23:10:50.214452', E'2026-01-22 23:10:50.214452'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisGWPLifetimeEmbodiedCarbonEmissionsAsync', E'Allow', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisGWPLifetimeEmbodiedCarbonByStageAndAnalysisAsync', E'Allow', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisAcLifetimeEmbodiedCarbonEmissionsAsync', E'Allow', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisAcLifetimeEmbodiedCarbonByStageAndAnalysisAsync', E'Allow', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisDoNRELifetimeEmbodiedCarbonEmissionsAsync', E'Allow', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisDoNRELifetimeEmbodiedCarbonByStageAndAnalysisAsync', E'Allow', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisEuLifetimeEmbodiedCarbonEmissionsAsync', E'Allow', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisEuLifetimeEmbodiedCarbonByStageAndAnalysisAsync', E'Allow', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisODLifetimeEmbodiedCarbonEmissionsAsync', E'Allow', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisODLifetimeEmbodiedCarbonByStageAndAnalysisAsync', E'Allow', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisOFLifetimeEmbodiedCarbonEmissionsAsync', E'Allow', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisOFLifetimeEmbodiedCarbonByStageAndAnalysisAsync', E'Allow', E'2026-01-23 15:57:19.742857', E'2026-01-23 15:57:19.742857'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisOFHighlightsEmbodiedCarbonEmissionsAsync', E'Allow', E'2026-01-27 23:59:38.635996', E'2026-01-27 23:59:38.635996'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisOFHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Allow', E'2026-01-27 23:59:38.714995', E'2026-01-27 23:59:38.714995'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisOFHighlightsCumulativeLifeCycleEmissionsAsync', E'Allow', E'2026-01-27 23:59:38.804995', E'2026-01-27 23:59:38.804995'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisOFHighlightsTopEmissionCategoryAsync', E'Allow', E'2026-01-27 23:59:38.880797', E'2026-01-27 23:59:38.880797'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisOFHighlightsPastYearCarbonIntensityAsync', E'Allow', E'2026-01-27 23:59:38.963264', E'2026-01-27 23:59:38.963264'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisOFHighlightsEnergyConsumptionVsRenewableAsync', E'Allow', E'2026-01-27 23:59:39.04301', E'2026-01-27 23:59:39.04301'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisODHighlightsEmbodiedCarbonEmissionsAsync', E'Allow', E'2026-01-28 00:16:20.860121', E'2026-01-28 00:16:20.860121'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisODHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Allow', E'2026-01-28 00:16:20.935903', E'2026-01-28 00:16:20.935903'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisODHighlightsCumulativeLifeCycleEmissionsAsync', E'Allow', E'2026-01-28 00:16:21.009987', E'2026-01-28 00:16:21.009987'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisODHighlightsTopEmissionCategoryAsync', E'Allow', E'2026-01-28 00:16:21.095817', E'2026-01-28 00:16:21.095817'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisODHighlightsPastYearCarbonIntensityAsync', E'Allow', E'2026-01-28 00:16:21.196907', E'2026-01-28 00:16:21.196907'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisODHighlightsEnergyConsumptionVsRenewableAsync', E'Allow', E'2026-01-28 00:16:21.26907', E'2026-01-28 00:16:21.26907'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisGWPHighlightsEmbodiedCarbonEmissionsAsync', E'Allow', E'2026-01-28 00:26:18.063829', E'2026-01-28 00:26:18.063829'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisGWPHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Allow', E'2026-01-28 00:26:18.149053', E'2026-01-28 00:26:18.149053'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisGWPHighlightsCumulativeLifeCycleEmissionsAsync', E'Allow', E'2026-01-28 00:26:18.232799', E'2026-01-28 00:26:18.232799'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisGWPHighlightsTopEmissionCategoryAsync', E'Allow', E'2026-01-28 00:26:18.309107', E'2026-01-28 00:26:18.309107'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisGWPHighlightsPastYearCarbonIntensityAsync', E'Allow', E'2026-01-28 00:26:18.422863', E'2026-01-28 00:26:18.422863'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisGWPHighlightsEnergyConsumptionVsRenewableAsync', E'Allow', E'2026-01-28 00:26:18.500759', E'2026-01-28 00:26:18.500759'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisEuHighlightsEmbodiedCarbonEmissionsAsync', E'Allow', E'2026-01-28 00:42:46.849923', E'2026-01-28 00:42:46.849923'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisEuHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Allow', E'2026-01-28 00:42:46.922889', E'2026-01-28 00:42:46.922889'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisEuHighlightsCumulativeLifeCycleEmissionsAsync', E'Allow', E'2026-01-28 00:42:47.005043', E'2026-01-28 00:42:47.005043'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisEuHighlightsTopEmissionCategoryAsync', E'Allow', E'2026-01-28 00:42:47.10088', E'2026-01-28 00:42:47.10088'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisEuHighlightsPastYearCarbonIntensityAsync', E'Allow', E'2026-01-28 00:42:47.175783', E'2026-01-28 00:42:47.175783'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisEuHighlightsEnergyConsumptionVsRenewableAsync', E'Allow', E'2026-01-28 00:42:47.259861', E'2026-01-28 00:42:47.259861'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisDoNREHighlightsEmbodiedCarbonEmissionsAsync', E'Allow', E'2026-01-28 00:58:54.736961', E'2026-01-28 00:58:54.736961'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisDoNREHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Allow', E'2026-01-28 00:58:54.814005', E'2026-01-28 00:58:54.814005'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisDoNREHighlightsCumulativeLifeCycleEmissionsAsync', E'Allow', E'2026-01-28 00:58:54.888806', E'2026-01-28 00:58:54.888806'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisDoNREHighlightsTopEmissionCategoryAsync', E'Allow', E'2026-01-28 00:58:54.967955', E'2026-01-28 00:58:54.967955'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisDoNREHighlightsPastYearCarbonIntensityAsync', E'Allow', E'2026-01-28 00:58:55.043158', E'2026-01-28 00:58:55.043158'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisDoNREHighlightsEnergyConsumptionVsRenewableAsync', E'Allow', E'2026-01-28 00:58:55.119953', E'2026-01-28 00:58:55.119953'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisAcHighlightsEmbodiedCarbonEmissionsAsync', E'Allow', E'2026-01-28 01:08:22.992853', E'2026-01-28 01:08:22.992853'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisAcHighlightsProjectCarbonIntensityBreakdownAsync', E'Allow', E'2026-01-28 01:08:23.067973', E'2026-01-28 01:08:23.067973'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisAcHighlightsCumulativeLifeCycleEmissionsAsync', E'Allow', E'2026-01-28 01:08:23.141405', E'2026-01-28 01:08:23.141405'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisAcHighlightsTopEmissionCategoryAsync', E'Allow', E'2026-01-28 01:08:23.215845', E'2026-01-28 01:08:23.215845'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisAcHighlightsPastYearCarbonIntensityAsync', E'Allow', E'2026-01-28 01:08:23.291776', E'2026-01-28 01:08:23.291776'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ecarbon:GetSingleAnalysisAcHighlightsEnergyConsumptionVsRenewableAsync', E'Allow', E'2026-01-28 01:08:23.391327', E'2026-01-28 01:08:23.391327'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetSingleAnalysisGWPAnnualCarbonEmissionsAsync', E'Allow', E'2026-02-16 17:38:09.826394', E'2026-02-16 17:38:09.826394'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisWaterPast12MonthsConsumptionAsync', E'Allow', E'2026-02-17 00:31:35.364839', E'2026-02-17 00:31:35.364839'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisWaterYearlyWaterConsumptionAsync', E'Allow', E'2026-02-17 00:31:35.447842', E'2026-02-17 00:31:35.447842'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisWaterAnnualWaterBreakdownAsync', E'Allow', E'2026-02-17 00:31:35.533774', E'2026-02-17 00:31:35.533774'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisYearOverYearWaterConsumptionAsync', E'Allow', E'2026-02-17 00:31:35.618982', E'2026-02-17 00:31:35.618982'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisGWPHighlightsOperationalCarbonEmissionsAsync', E'Allow', E'2026-02-17 01:13:38.316778', E'2026-02-17 01:13:38.316778'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisGWPHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Allow', E'2026-02-17 01:13:38.393835', E'2026-02-17 01:13:38.393835'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisGWPHighlightsCumulativeLifeCycleEmissionsAsync', E'Allow', E'2026-02-17 01:13:38.483757', E'2026-02-17 01:13:38.483757'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisGWPHighlightsTopEmissionCategoryAsync', E'Allow', E'2026-02-17 01:13:38.576921', E'2026-02-17 01:13:38.576921'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisGWPHighlightsPastYearCarbonIntensityAsync', E'Allow', E'2026-02-17 01:13:38.654962', E'2026-02-17 01:13:38.654962'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisGWPHighlightsEnergyConsumptionVsRenewableAsync', E'Allow', E'2026-02-17 01:13:38.761973', E'2026-02-17 01:13:38.761973'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisGWPAnnualCarbonEmissionsAsync', E'Allow', E'2026-02-17 01:20:48.817818', E'2026-02-17 01:20:48.817818');
INSERT INTO core."RolePermission" (role_id, permission_key, effect, "createdAt", "updatedAt") VALUES
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisECAnnualEnergyConsumptionIntensityAsync', E'Allow', E'2026-02-17 01:20:48.894172', E'2026-02-17 01:20:48.894172'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetMultiBuildingLifetimeGWPOperationalImpactsAsync', E'Allow', E'2026-02-18 15:47:06.793084', E'2026-02-18 15:47:06.793084'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetMultiBuildingLifetimeECOperationalImpactsAsync', E'Allow', E'2026-02-18 15:47:06.793084', E'2026-02-18 15:47:06.793084'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetMultiBuildingLifetimeWaterOperationalImpactsAsync', E'Allow', E'2026-02-18 15:47:06.793084', E'2026-02-18 15:47:06.793084'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetMultiBuildingLifetimeCEWOperationalImpactsAsync', E'Allow', E'2026-02-18 15:47:06.793084', E'2026-02-18 15:47:06.793084'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisGWPLifetimeOperationalCarbonEmissionsAsync', E'Allow', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisGWPLifetimeOperationalCarbonByStageAndAnalysisAsync', E'Allow', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisGWPHourlyCarbonIntensityAsync', E'Allow', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisGWPHourlyCarbonIntensityTableAsync', E'Allow', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisECLifetimeEnergyConsumptionAsync', E'Allow', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisECLifetimeEnergyConsumptionByStageAndAnalysisAsync', E'Allow', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisECHourlyEnergyConsumptionAsync', E'Allow', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisECHourlyEnergyConsumptionTableAsync', E'Allow', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisWaterLifetimeWaterConsumptionBreakdownAsync', E'Allow', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisWaterLifetimeWaterConsumptionByStageAndAnalysisAsync', E'Allow', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisCEWLifetimeWasteBreakdownAsync', E'Allow', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetSingleAnalysisCEWLifetimeWasteByStageAndAnalysisAsync', E'Allow', E'2026-02-18 15:56:37.826272', E'2026-02-18 15:56:37.826272'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetSingleAnalysisGWPLifetimeCombinedLifeCycleCarbonEmissionsAsync', E'Allow', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetSingleAnalysisGWPLifetimeLifeCycleCarbonByStageAndAnalysisTypeAsync', E'Allow', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetSingleAnalysisGWPHighlightsCombinedLifeCycleCarbonEmissionsAsync', E'Allow', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetSingleAnalysisGWPHighlightsProjectWiseCarbonIntensityBreakdownAsync', E'Allow', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetSingleAnalysisGWPHighlightsCumulativeLifeCycleEmissionsAsync', E'Allow', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetSingleAnalysisGWPHighlightsTopEmissionCategoryAsync', E'Allow', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetSingleAnalysisGWPHighlightsPastYearCarbonIntensityAsync', E'Allow', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetSingleAnalysisGWPHighlightsEnergyConsumptionVsRenewableAsync', E'Allow', E'2026-02-18 16:07:11.369107', E'2026-02-18 16:07:11.369107'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetGWPCarbonIntensityAnnualAsync', E'Allow', E'2026-02-18 16:24:03.23015', E'2026-02-18 16:24:03.23015'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetEnergyConsumptionIntensityAnnualAsync', E'Allow', E'2026-02-18 16:24:03.23015', E'2026-02-18 16:24:03.23015'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetWaterConsumptionIntensityAnnualAsync', E'Allow', E'2026-02-18 16:24:03.23015', E'2026-02-18 16:24:03.23015'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ocarbon:GetCEWWasteIntensityAnnualAsync', E'Allow', E'2026-02-18 16:24:03.23015', E'2026-02-18 16:24:03.23015'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:SearchEEFilterAsync', E'Allow', E'2026-03-04 12:52:47.562493', E'2026-03-04 12:52:47.562493'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetAllEEFilterAsync', E'Allow', E'2026-03-04 12:52:47.562493', E'2026-03-04 12:52:47.562493'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'ccarbon:GetProjectsWithBuildingsAsync', E'Allow', E'2026-03-11 09:18:37.862345', E'2026-03-11 09:18:37.862345'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:GetPaginatedEEFileUploadHistoryAsync', E'Allow', E'2026-04-06 00:38:13.329', E'2026-04-06 00:38:13.329'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'reporting:RevertEEFileUploadHistoryAsync', E'Allow', E'2026-04-06 00:38:13.312', E'2026-04-06 00:38:13.312'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetElectricalUsageIndexWidgetAsync', E'Allow', E'2026-04-15 17:04:41.616', E'2026-04-15 17:04:41.616'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetAreaDensityWidgetAsync', E'Allow', E'2026-04-15 17:04:41.594', E'2026-04-15 17:04:41.594'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetAreaEnergyPerformanceWidgetAsync', E'Allow', E'2026-04-15 17:04:41.591', E'2026-04-15 17:04:41.591'),
(E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'electrical:GetAreaElectricityUseOverviewAsync', E'Allow', E'2026-04-15 17:04:41.553', E'2026-04-15 17:04:41.553');


--
-- Data for Name: User; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
INSERT INTO core."User" (id, role_id, full_name, email_address, status, area_code, mobile_number, device_id, device_fcm_token, image_url, last_login_datetime, datetime_format_preference, date_format_preference, device_brand, device_os_version, app_version_name, app_version_code, metadata, "createdAt", "updatedAt", first_name, last_name) VALUES
(E'94c4b541-319a-4e1b-90a6-63b102236ce3', E'aea67cf8-42cd-4d47-a11c-842c6fc20403', E'Thong Huynh', E'thong.huynh@coe.surbana.tech', E'Active', NULL, NULL, NULL, E'123', NULL, NULL, E'YYYY-MM-DD HH:mm:ss', E'YYYY-MM-DD', NULL, NULL, NULL, NULL, NULL, E'2025-05-07 13:28:35.855', E'2025-05-07 13:28:35.855', NULL, NULL);


--
-- Data for Name: UserAccess; Type: TABLE DATA; Schema: core; Owner: postgres
--

-- Converted from COPY FROM stdin for Npgsql compatibility
-- Empty COPY block skipped for core."UserAccess"


--
-- PostgreSQL database dump complete
--
