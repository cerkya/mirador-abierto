CREATE TABLE "fogacoop_cooperativas" (
	"socrata_id" text PRIMARY KEY NOT NULL,
	"source_updated_at" timestamp with time zone,
	"nit" text,
	"razonsocial" text,
	"sigla" text,
	"fechainscripcion" text,
	"nombredpto" text,
	"nombremnpio" text,
	"inscrita" text,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE INDEX "fogacoop_cooperativas_nit_idx" ON "fogacoop_cooperativas" USING btree ("nit");
