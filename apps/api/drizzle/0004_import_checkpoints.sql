CREATE TABLE "import_checkpoints" (
	"source_id" text PRIMARY KEY NOT NULL,
	"since" text,
	"after_id" text NOT NULL,
	"newest" text,
	"set_at" timestamp with time zone DEFAULT now() NOT NULL
);
