DELETE FROM "zonas_wifi" WHERE "fuente" <> 'bogota-zonas-wifi';
ALTER TABLE "zonas_wifi" DROP COLUMN IF EXISTS "fuente";
