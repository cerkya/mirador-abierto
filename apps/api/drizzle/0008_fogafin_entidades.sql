CREATE TABLE "fogafin_entidades" (
	"socrata_id" text PRIMARY KEY NOT NULL,
	"source_updated_at" timestamp with time zone,
	"codigo_tipo_entidad_de_la" text,
	"tipo_de_entidad" text,
	"codigo_entidad_de_la" text,
	"nombre_entidad_de_la" text,
	"fecha_de_inscripcion_a_fogafin" text,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
