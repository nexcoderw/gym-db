BEGIN;
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '60s';

-- CreateTable
CREATE TABLE "owner_mfa_credentials" (
    "user_id" UUID NOT NULL,
    "encrypted_secret" BYTEA NOT NULL,
    "initialization_vector" BYTEA NOT NULL,
    "authentication_tag" BYTEA NOT NULL,
    "encryption_key_id" VARCHAR(64) NOT NULL,
    "encryption_version" INTEGER NOT NULL,
    "last_step" BIGINT NOT NULL,
    "recovery_digests" VARCHAR(64)[] NOT NULL,
    "verified_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "owner_mfa_credentials_pkey" PRIMARY KEY ("user_id")
);

-- CreateTable
CREATE TABLE "owner_mfa_challenges" (
    "user_id" UUID NOT NULL,
    "token_digest" VARCHAR(64) NOT NULL,
    "portal_slug" VARCHAR(80),
    "invitation" BOOLEAN NOT NULL,
    "attempts" INTEGER NOT NULL DEFAULT 0,
    "issued_at" TIMESTAMPTZ(3) NOT NULL,
    "expires_at" TIMESTAMPTZ(3) NOT NULL,
    "encrypted_secret" BYTEA,
    "initialization_vector" BYTEA,
    "authentication_tag" BYTEA,
    "encryption_key_id" VARCHAR(64),
    "encryption_version" INTEGER,

    CONSTRAINT "owner_mfa_challenges_pkey" PRIMARY KEY ("user_id")
);

-- CreateIndex
CREATE UNIQUE INDEX "owner_mfa_challenges_token_digest_key" ON "owner_mfa_challenges"("token_digest");

-- CreateIndex
CREATE INDEX "owner_mfa_challenges_expires_at_idx" ON "owner_mfa_challenges"("expires_at");

-- AddForeignKey
ALTER TABLE "owner_mfa_credentials" ADD CONSTRAINT "owner_mfa_credentials_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE RESTRICT;

-- AddForeignKey
ALTER TABLE "owner_mfa_challenges" ADD CONSTRAINT "owner_mfa_challenges_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE RESTRICT;

ALTER TABLE owner_mfa_credentials ADD CONSTRAINT owner_mfa_credentials_material_check CHECK (
    octet_length(encrypted_secret) = 32 AND octet_length(initialization_vector) = 12
    AND octet_length(authentication_tag) = 16 AND encryption_version = 1 AND last_step >= 0
    AND cardinality(recovery_digests) <= 8
    AND array_position(recovery_digests, NULL) IS NULL
    AND (cardinality(recovery_digests) = 0 OR
        array_to_string(recovery_digests, ',') COLLATE "C" ~ '^[a-f0-9]{64}(,[a-f0-9]{64}){0,7}$')
);

ALTER TABLE owner_mfa_challenges ADD CONSTRAINT owner_mfa_challenges_proof_check CHECK (
    token_digest COLLATE "C" ~ '^[a-f0-9]{64}$' AND attempts BETWEEN 0 AND 5
    AND expires_at > issued_at AND expires_at <= issued_at + interval '5 minutes'
    AND (num_nonnulls(encrypted_secret, initialization_vector, authentication_tag,
                      encryption_version, encryption_key_id) = 0
        OR (octet_length(encrypted_secret) = 32 AND octet_length(initialization_vector) = 12
            AND octet_length(authentication_tag) = 16 AND encryption_version = 1
            AND encryption_key_id IS NOT NULL) IS TRUE)
);

REVOKE ALL ON TABLE owner_mfa_credentials, owner_mfa_challenges FROM PUBLIC;
COMMIT;
