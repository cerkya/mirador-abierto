CREATE INDEX IF NOT EXISTS "secop_contratos_obras_ciudad_idx" ON "secop_contratos" USING btree ((translate(upper("ciudad"), 'ÁÉÍÓÚÜÑáéíóúüñ', 'AEIOUUNAEIOUUN')) text_pattern_ops) WHERE "tipo_de_contrato" = 'Obra';--> statement-breakpoint
CREATE INDEX IF NOT EXISTS "secop_contratos_obras_id_idx" ON "secop_contratos" USING btree ("id_contrato") WHERE "tipo_de_contrato" = 'Obra';
