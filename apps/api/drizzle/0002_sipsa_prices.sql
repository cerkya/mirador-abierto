CREATE TABLE "sipsa_prices" (
	"fecha" date NOT NULL,
	"fuente_id" integer NOT NULL,
	"fuente" text NOT NULL,
	"municipio_id" text NOT NULL,
	"municipio" text NOT NULL,
	"departamento" text NOT NULL,
	"grupo" text NOT NULL,
	"articulo" text NOT NULL,
	"minimo_kg" numeric(12, 2) NOT NULL,
	"maximo_kg" numeric(12, 2) NOT NULL,
	"promedio_kg" numeric(12, 2) NOT NULL,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "sipsa_prices_pk" PRIMARY KEY ("fecha", "fuente_id", "articulo")
);
--> statement-breakpoint
CREATE INDEX "sipsa_prices_articulo_fecha_idx" ON "sipsa_prices" USING btree ("articulo", "fecha" DESC);
