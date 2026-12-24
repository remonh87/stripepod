BEGIN;

--
-- ACTION CREATE TABLE
--
CREATE TABLE "subscriptions" (
    "id" bigserial PRIMARY KEY,
    "userId" uuid NOT NULL,
    "stripeCustomerId" text NOT NULL,
    "stripeSubscriptionId" text NOT NULL,
    "status" text NOT NULL,
    "currentPeriodEnd" timestamp without time zone,
    "createdAt" timestamp without time zone NOT NULL
);

-- Indexes
CREATE INDEX "subscriptions_user_id_idx" ON "subscriptions" USING btree ("userId");
CREATE UNIQUE INDEX "subscriptions_stripe_id_idx" ON "subscriptions" USING btree ("stripeSubscriptionId");


--
-- MIGRATION VERSION FOR stripepod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('stripepod', '20261221201327513-add-subscriptions', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261221201327513-add-subscriptions', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_idp
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_idp', '20261015164015382', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261015164015382', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_core
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_core', '20260924105232991', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260924105232991', "timestamp" = now();


COMMIT;
