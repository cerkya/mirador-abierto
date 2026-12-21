CREATE TABLE "rues_matriculas" (
	"socrata_id" text PRIMARY KEY NOT NULL,
	"source_updated_at" timestamp with time zone,
	"codigo_camara" text,
	"camara_comercio" text,
	"matricula" text,
	"razon_social" text,
	"sigla" text,
	"clase_identificacion" text,
	"nit" text,
	"digito_verificacion" text,
	"cod_ciiu_act_econ_pri" text,
	"cod_ciiu_act_econ_sec" text,
	"fecha_matricula" text,
	"fecha_renovacion" text,
	"ultimo_ano_renovado" text,
	"fecha_vigencia" text,
	"fecha_cancelacion" text,
	"tipo_sociedad" text,
	"organizacion_juridica" text,
	"categoria_matricula" text,
	"estado_matricula" text,
	"fecha_actualizacion" text,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "rues_establecimientos" (
	"socrata_id" text PRIMARY KEY NOT NULL,
	"source_updated_at" timestamp with time zone,
	"codigo_camara" text,
	"camara_comercio" text,
	"matricula" text,
	"ultimo_ano_renovado" text,
	"fecha_renovacion" text,
	"razon_social" text,
	"estado_matricula" text,
	"cod_ciiu_act_econ_pri" text,
	"cod_ciiu_act_econ_sec" text,
	"fecha_cancelacion" text,
	"nit_propietario" text,
	"digito_verificacion" text,
	"codigo_camara_propietario" text,
	"camara_comercio_propitario" text,
	"matr_cula_propietario" text,
	"tipo_propietario" text,
	"categoria_matricula" text,
	"fecha_matricula" text,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "superfinanciera_entidades" (
	"socrata_id" text PRIMARY KEY NOT NULL,
	"source_updated_at" timestamp with time zone,
	"tipo_entidad" text,
	"cod_entidad" text,
	"razon_social" text,
	"direccion" text,
	"ciudad" text,
	"numeroidentificacion" text,
	"uripaginaweb" text,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "invima_cum" (
	"socrata_id" text PRIMARY KEY NOT NULL,
	"source_updated_at" timestamp with time zone,
	"expediente" text,
	"producto" text,
	"titular" text,
	"registrosanitario" text,
	"fechaexpedicion" text,
	"fechavencimiento" text,
	"estadoregistro" text,
	"expedientecum" text,
	"consecutivocum" text,
	"cantidadcum" text,
	"descripcioncomercial" text,
	"estadocum" text,
	"fechaactivo" text,
	"fechainactivo" text,
	"muestramedica" text,
	"unidad" text,
	"atc" text,
	"descripcionatc" text,
	"viaadministracion" text,
	"concentracion" text,
	"principioactivo" text,
	"unidadmedida" text,
	"cantidad" text,
	"unidadreferencia" text,
	"formafarmaceutica" text,
	"nombrerol" text,
	"tiporol" text,
	"modalidad" text,
	"ium" text,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "secop_contratos" (
	"socrata_id" text PRIMARY KEY NOT NULL,
	"source_updated_at" timestamp with time zone,
	"nombre_entidad" text,
	"nit_entidad" text,
	"codigo_entidad" text,
	"departamento" text,
	"ciudad" text,
	"orden" text,
	"sector" text,
	"proceso_de_compra" text,
	"id_contrato" text,
	"referencia_del_contrato" text,
	"estado_contrato" text,
	"descripcion_del_proceso" text,
	"objeto_del_contrato" text,
	"tipo_de_contrato" text,
	"modalidad_de_contratacion" text,
	"fecha_de_firma" text,
	"fecha_de_inicio_del_contrato" text,
	"fecha_de_fin_del_contrato" text,
	"tipodocproveedor" text,
	"documento_proveedor" text,
	"proveedor_adjudicado" text,
	"es_pyme" text,
	"valor_del_contrato" text,
	"valor_pagado" text,
	"urlproceso" text,
	"ultima_actualizacion" text,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "secop_multas" (
	"socrata_id" text PRIMARY KEY NOT NULL,
	"source_updated_at" timestamp with time zone,
	"id_proceso" text,
	"referencia_proceso" text,
	"id_contrato" text,
	"codigo_entidad_creadora" text,
	"nombre_entidad_creadora" text,
	"nombre_proveedor_objeto_de" text,
	"valor" text,
	"valor_pagado" text,
	"fecha_evento" text,
	"numero_de_acto" text,
	"tipo_de_sancion" text,
	"estado" text,
	"tipo" text,
	"fecha_carga" text,
	"imported_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "import_watermarks" (
	"source_id" text PRIMARY KEY NOT NULL,
	"updated_at" text NOT NULL,
	"set_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE INDEX "rues_matriculas_nit_idx" ON "rues_matriculas" USING btree ("nit");
--> statement-breakpoint
CREATE INDEX "rues_matriculas_razon_social_idx" ON "rues_matriculas" USING btree ("razon_social");
--> statement-breakpoint
CREATE INDEX "rues_establecimientos_nit_propietario_idx" ON "rues_establecimientos" USING btree ("nit_propietario");
--> statement-breakpoint
CREATE INDEX "secop_contratos_documento_proveedor_idx" ON "secop_contratos" USING btree ("documento_proveedor");
--> statement-breakpoint
CREATE INDEX "secop_contratos_nit_entidad_idx" ON "secop_contratos" USING btree ("nit_entidad");
--> statement-breakpoint
CREATE INDEX "invima_cum_expediente_idx" ON "invima_cum" USING btree ("expediente");
