DROP TABLE IF EXISTS "reps_geocodificaciones";
ALTER TABLE "reps_sedes" DROP CONSTRAINT IF EXISTS "reps_sedes_coordenadas_check";
ALTER TABLE "reps_sedes" DROP COLUMN IF EXISTS "geocodificado_clave";
ALTER TABLE "reps_sedes" DROP COLUMN IF EXISTS "longitud";
ALTER TABLE "reps_sedes" DROP COLUMN IF EXISTS "latitud";
ALTER TABLE "reps_sedes" DROP COLUMN IF EXISTS "t_lefonosede";
