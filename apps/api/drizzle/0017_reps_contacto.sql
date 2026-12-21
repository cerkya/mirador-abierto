ALTER TABLE "reps_sedes" ADD COLUMN "t_lefonosede" text;--> statement-breakpoint
ALTER TABLE "reps_sedes" ADD COLUMN "latitud" double precision;--> statement-breakpoint
ALTER TABLE "reps_sedes" ADD COLUMN "longitud" double precision;--> statement-breakpoint
ALTER TABLE "reps_sedes" ADD COLUMN "geocodificado_clave" text;--> statement-breakpoint
ALTER TABLE "reps_sedes" ADD CONSTRAINT "reps_sedes_coordenadas_check" CHECK (("latitud" IS NULL) = ("longitud" IS NULL));--> statement-breakpoint
CREATE TABLE "reps_geocodificaciones" (
	"clave" text PRIMARY KEY NOT NULL,
	"estado" text NOT NULL,
	"latitud" double precision,
	"longitud" double precision,
	"fuente" text NOT NULL,
	"geocodificado_en" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "reps_geocodificaciones_estado_check" CHECK ("estado" IN ('ok', 'sin_resultado')),
	CONSTRAINT "reps_geocodificaciones_coordenadas_check" CHECK (("estado" = 'ok') = ("latitud" IS NOT NULL AND "longitud" IS NOT NULL))
);
