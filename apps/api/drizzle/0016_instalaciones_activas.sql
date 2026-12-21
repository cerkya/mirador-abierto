CREATE TABLE "instalaciones_activas_mes" (
	"mes" text PRIMARY KEY NOT NULL,
	"total" integer DEFAULT 0 NOT NULL,
	CONSTRAINT "instalaciones_activas_mes_mes_check" CHECK ("mes" ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'),
	CONSTRAINT "instalaciones_activas_mes_total_check" CHECK ("total" >= 0)
);
