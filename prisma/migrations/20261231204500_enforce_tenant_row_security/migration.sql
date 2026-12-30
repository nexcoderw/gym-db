-- One atomic cutover. Refuse to combine with unknown permissive policies.
BEGIN;
SET LOCAL lock_timeout = '5s';

DO $migration$
DECLARE
    target text;
BEGIN
    FOREACH target IN ARRAY ARRAY[
        'organization_members', 'organization_member_subscriptions',
        'organization_payments', 'organization_payment_allocations',
        'organization_payment_refunds', 'organization_payment_audit_events'
    ] LOOP
        EXECUTE format('LOCK TABLE public.%I IN ACCESS EXCLUSIVE MODE', target);
        IF EXISTS (
            SELECT FROM pg_catalog.pg_policy
            WHERE polrelid = format('public.%I', target)::regclass
        ) THEN
            RAISE EXCEPTION 'Review existing row policies on % before migration', target;
        END IF;

        -- Keep the indexed column bare. Missing or reset settings compare against NULL.
        -- A malformed nonempty setting aborts the statement instead of granting access.
        EXECUTE format($policy$
            CREATE POLICY tenant_organization ON public.%I FOR ALL
            USING (organization_id = NULLIF(pg_catalog.current_setting('app.current_organization_id', true), '')::uuid)
            WITH CHECK (organization_id = NULLIF(pg_catalog.current_setting('app.current_organization_id', true), '')::uuid)
        $policy$, target);
        EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', target);
        EXECUTE format('ALTER TABLE public.%I FORCE ROW LEVEL SECURITY', target);
    END LOOP;
END
$migration$;

COMMIT;
