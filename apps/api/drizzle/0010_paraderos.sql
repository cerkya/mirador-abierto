CREATE TABLE "paraderos_zonales" (
	"codigo" text PRIMARY KEY NOT NULL,
	"nombre" text NOT NULL,
	"direccion" text,
	"latitud" double precision NOT NULL,
	"longitud" double precision NOT NULL,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "estaciones_troncales" (
	"codigo" text PRIMARY KEY NOT NULL,
	"nombre" text NOT NULL,
	"direccion" text,
	"latitud" double precision NOT NULL,
	"longitud" double precision NOT NULL,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
