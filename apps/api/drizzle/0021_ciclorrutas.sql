CREATE TABLE "ciclorrutas" (
	"codigo" text PRIMARY KEY NOT NULL,
	"coordenadas" jsonb NOT NULL,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
