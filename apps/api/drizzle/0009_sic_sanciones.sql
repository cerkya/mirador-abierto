CREATE TABLE "sic_sanciones" (
	"socrata_id" text PRIMARY KEY NOT NULL,
	"source_updated_at" timestamp with time zone,
	"radicado" text,
	"res_sancion" text,
	"fecha_emitida" text,
	"multado" text,
	"valor" text,
	"conducta" text,
	"sector" text,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
