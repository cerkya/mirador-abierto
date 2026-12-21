CREATE TABLE "market_prices" (
	"source_id" text NOT NULL,
	"fecha" date NOT NULL,
	"producto" text NOT NULL,
	"presentacion" text NOT NULL,
	"cantidad" numeric NOT NULL,
	"precio_extra" numeric,
	"precio_primera" numeric,
	"variacion" text,
	"kilos" numeric,
	"libra_extra" numeric,
	"libra_primera" numeric,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "market_prices_pk" PRIMARY KEY ("source_id", "fecha", "producto", "presentacion", "cantidad"),
	CONSTRAINT "market_prices_variacion_check" CHECK ("variacion" IS NULL OR "variacion" IN ('estable', 'sube', 'baja'))
);
--> statement-breakpoint
CREATE INDEX "market_prices_producto_fecha_idx" ON "market_prices" USING btree ("producto", "fecha" DESC);
