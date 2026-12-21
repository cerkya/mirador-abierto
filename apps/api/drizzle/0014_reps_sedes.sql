CREATE TABLE "reps_sedes" (
	"socrata_id" text PRIMARY KEY NOT NULL,
	"source_updated_at" timestamp with time zone,
	"codigoprestador" text,
	"nombreprestador" text,
	"codigohabilitacionsede" text,
	"nombresede" text,
	"tipoid" text,
	"numeroidentificacion" text,
	"naturalezajuridica" text,
	"ese" text,
	"municipiosede" text,
	"departamentodededesc" text,
	"municipiosededesc" text,
	"direcci_nsede" text,
	"claseprestador" text,
	"fecha_corte_reps" text,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);--> statement-breakpoint
CREATE INDEX IF NOT EXISTS "reps_sedes_nombre_idx" ON "reps_sedes" USING gin (to_tsvector('simple', regexp_replace(replace(translate(upper(coalesce("nombreprestador", '') || ' ' || coalesce("nombresede", '')), 'ÀÁÂÃÄÅÈÉÊËÌÍÎÏÒÓÔÕÖÙÚÛÜÑÇÝàáâãäåèéêëìíîïòóôõöùúûüñçý', 'AAAAAAEEEEIIIIOOOOOUUUUNCYAAAAAAEEEEIIIIOOOOOUUUUNCY'), '.', ''), '[^A-Z0-9]+', ' ', 'g')));--> statement-breakpoint
CREATE INDEX IF NOT EXISTS "reps_sedes_sede_idx" ON "reps_sedes" USING btree ("codigohabilitacionsede");--> statement-breakpoint
CREATE INDEX IF NOT EXISTS "reps_sedes_prestador_idx" ON "reps_sedes" USING btree ("codigoprestador");--> statement-breakpoint
CREATE INDEX IF NOT EXISTS "reps_sedes_nit_idx" ON "reps_sedes" USING btree ("numeroidentificacion");--> statement-breakpoint
CREATE INDEX IF NOT EXISTS "reps_sedes_actualizado_idx" ON "reps_sedes" USING btree ("source_updated_at" DESC NULLS LAST);
