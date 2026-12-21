CREATE TABLE "api_keys" (
	"id" serial PRIMARY KEY NOT NULL,
	"prefix" text NOT NULL,
	"secret_hash" bytea NOT NULL,
	"project" text NOT NULL,
	"contact_email" text NOT NULL,
	"per_minute" integer NOT NULL,
	"daily_quota" integer NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"revoked_at" timestamp with time zone,
	CONSTRAINT "api_keys_secret_hash_unique" UNIQUE("secret_hash"),
	CONSTRAINT "api_keys_secret_hash_check" CHECK (octet_length("secret_hash") = 32),
	CONSTRAINT "api_keys_per_minute_check" CHECK ("per_minute" > 0),
	CONSTRAINT "api_keys_daily_quota_check" CHECK ("daily_quota" > 0)
);
--> statement-breakpoint
CREATE TABLE "api_key_days" (
	"key_id" integer NOT NULL REFERENCES "api_keys"("id") ON DELETE CASCADE,
	"day" date NOT NULL,
	"requests" integer NOT NULL,
	CONSTRAINT "api_key_days_pk" PRIMARY KEY("key_id","day")
);
--> statement-breakpoint
CREATE TABLE "api_key_usage" (
	"key_id" integer NOT NULL REFERENCES "api_keys"("id") ON DELETE CASCADE,
	"day" date NOT NULL,
	"endpoint" text NOT NULL,
	"requests" integer NOT NULL,
	CONSTRAINT "api_key_usage_pk" PRIMARY KEY("key_id","day","endpoint")
);
--> statement-breakpoint
CREATE INDEX "api_key_usage_day_idx" ON "api_key_usage" USING btree ("day");
