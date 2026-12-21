CREATE TABLE "supersolidaria_entidades" (
	"socrata_id" text PRIMARY KEY NOT NULL,
	"source_updated_at" timestamp with time zone,
	"codentidad" text,
	"fechaultirepo" text,
	"mes" text,
	"a_o" text,
	"nombreentidad" text,
	"sigla" text,
	"nit" text,
	"nombretipo" text,
	"departamento" text,
	"municipio" text,
	"codactividad" text,
	"nombreactividad" text,
	"supervision" text,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE INDEX "supersolidaria_entidades_nit_idx" ON "supersolidaria_entidades" USING btree ("nit", "fechaultirepo");
