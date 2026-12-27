-- CreateTable
CREATE TABLE "rate_limit_windows" (
    "bucket" VARCHAR(64) NOT NULL,
    "hits" INTEGER NOT NULL,
    "expires_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "rate_limit_windows_pkey" PRIMARY KEY ("bucket"),
    CONSTRAINT "rate_limit_windows_values_check"
        CHECK ("hits" > 0 AND "bucket" COLLATE "C" ~ '^[0-9a-f]{64}$')
);

REVOKE ALL ON TABLE "rate_limit_windows" FROM PUBLIC;

-- CreateIndex
CREATE INDEX "rate_limit_windows_expiry_idx" ON "rate_limit_windows"("expires_at");
