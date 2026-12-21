ALTER TABLE "zonas_wifi" ADD COLUMN "fuente" text DEFAULT 'bogota-zonas-wifi' NOT NULL;--> statement-breakpoint
ALTER TABLE "zonas_wifi" ALTER COLUMN "fuente" DROP DEFAULT;
