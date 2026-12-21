CREATE TABLE "zonas_wifi" (
	"codigo" text PRIMARY KEY NOT NULL,
	"nombre" text NOT NULL,
	"direccion" text,
	"latitud" double precision NOT NULL,
	"longitud" double precision NOT NULL,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
