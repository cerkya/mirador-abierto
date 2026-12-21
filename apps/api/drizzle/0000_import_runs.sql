CREATE TABLE "import_runs" (
	"id" serial PRIMARY KEY NOT NULL,
	"source_id" text NOT NULL,
	"status" text NOT NULL,
	"started_at" timestamp with time zone DEFAULT now() NOT NULL,
	"finished_at" timestamp with time zone,
	"row_count" integer,
	"error" text,
	CONSTRAINT "import_runs_status_check" CHECK ("status" IN ('running', 'ok', 'failed'))
);
--> statement-breakpoint
CREATE INDEX "import_runs_source_finished_idx" ON "import_runs" USING btree ("source_id","finished_at");
