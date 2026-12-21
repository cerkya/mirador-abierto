export type Bloque = string | string[];

export type Seccion = { titulo: string; bloques: Bloque[] };

export const TITULO = 'Política de privacidad de Mirador';

export const ACTUALIZACION = 'Última actualización: 14 de diciembre de 2026';

export const SECCIONES: Seccion[] = [
  {
    titulo: '1. Quién es responsable',
    bloques: [
      'Mirador es una aplicación de CERKYA S.A.S. (NIT 902.085.692-3), Carrera 87B Bis A # 73C-30 Sur, Bogotá D.C., Colombia. Para preguntas sobre tus datos escribe a datos@cerkya.com. Para ayuda con la app, escribe a soporte@cerkya.com.',
      'Mirador no es una aplicación del Estado colombiano. Muestra datos abiertos publicados por entidades públicas.',
    ],
  },
  {
    titulo: '2. Qué hace Mirador con tus datos, en corto',
    bloques: [
      [
        'No necesitas crear una cuenta ni darnos tu nombre, tu correo, tu teléfono o tu cédula.',
        'Casi todo lo que guardas se queda en tu teléfono.',
        'Tu ubicación se usa solo en tu teléfono y no la enviamos. Para mostrarte buses y rutas enviamos el código del paradero, no tu ubicación.',
        'Las estadísticas de uso y los informes de fallos se envían solo si activas «Ayudar a mejorar Mirador» en Ajustes. Empieza apagado.',
      ],
    ],
  },
  {
    titulo: '3. Lo que se guarda solo en tu teléfono',
    bloques: [
      [
        'Tus ajustes: tamaño de letra, tema y lectura en voz alta.',
        'Un número de instalación al azar, que no tiene tu nombre ni tu teléfono. Lo ves en Ajustes y sirve si nos escribes para pedir ayuda.',
        'Las obras que sigues.',
        'Tus recordatorios de medicinas: nombre del medicamento y hora. No se incluyen en las copias de seguridad de Android.',
        'Tus borradores de queja y las quejas que marcas como enviadas: tema, fecha, a quién la enviaste y número de radicado. Nunca tu nombre, tu cédula ni el texto de tu carta.',
        'Listas públicas descargadas (medicinas, paraderos, ciclorrutas, zonas WiFi, pico y placa y precios) para que funcionen sin internet.',
        'Tu decisión sobre las estadísticas de uso.',
      ],
      'Puedes borrar todo esto desde los ajustes de Android, en Almacenamiento, Borrar datos, o desinstalando la app.',
    ],
  },
  {
    titulo: '4. Lo que sale de tu teléfono',
    bloques: [
      'Cuando consultas algo, tu teléfono pide los datos a nuestro servidor (api-mirador.cerkya.com) por una conexión cifrada (HTTPS). Según lo que hagas, enviamos:',
      [
        'el NIT o el nombre de la empresa que revisas;',
        'el municipio y la palabra que escribes para buscar obras, o el número de contrato de las obras que sigues;',
        'el nombre o el NIT y el municipio de la clínica que buscas;',
        'el nombre del municipio para ver el gasto público;',
        'el código de los paraderos más cercanos, para mostrarte los próximos buses, y el de los dos paraderos de tu viaje cuando buscas una ruta. Si pides ver dónde va un bus, también enviamos el código de su ruta. Es el código del paradero, no tu ubicación.',
      ],
      'No enviamos tu ubicación, tu nombre, tu cédula, tus recordatorios, tus borradores, ni la foto de la caja de un medicamento.',
      'Como en cualquier servicio de internet, tu dirección IP llega a nuestro servidor y al servicio que lo protege (Cloudflare). La app del servidor no guarda un registro de las consultas. Nuestro proveedor de alojamiento y Cloudflare pueden conservar registros técnicos de conexión por motivos de seguridad, según sus propias políticas.',
      'Una vez al mes la app le dice a nuestro servidor «esta instalación está activa», sin enviar nada más. Solo guardamos un total por mes, sin el número de instalación ni la dirección IP, para saber cuántas personas usan Mirador.',
      'Para dibujar el mapa de paraderos, tu teléfono descarga las imágenes del mapa de la zona que muestra desde OpenStreetMap (tile.openstreetmap.org). OpenStreetMap recibe tu dirección IP y qué parte del mapa se pidió, según su propia política de privacidad.',
      'Cuando compartes una tarjeta o un borrador, tú eliges la aplicación que lo recibe (por ejemplo WhatsApp). Mirador no recibe copia.',
    ],
  },
  {
    titulo: '5. Permisos del teléfono',
    bloques: [
      [
        'Ubicación (aproximada o exacta): la primera vez la pide un botón como «Permitir ubicación» o «Buscar WiFi gratis cerca de mí». Si la permites, la app también la usa al abrirse para mostrarte tu paradero más cercano. Se usa para calcular en tu teléfono la estación, la zona o el paradero más cercano. Tu ubicación no se guarda en nuestro servidor ni se envía; solo enviamos el código del paradero y, si pides ver dónde va un bus, el código de su ruta.',
        'Notificaciones: para avisarte de los recordatorios de medicinas que tú programas.',
        'Alarmas y recordatorios (hora exacta): para que el recordatorio suene a la hora que elegiste. Si no lo permites, puede llegar hasta una hora tarde.',
        'Iniciar con el teléfono: para volver a programar tus recordatorios cuando reinicias el celular.',
        'Cámara: la app abre la cámara del sistema cuando eliges leer el registro de una caja. La foto se lee en tu teléfono con reconocimiento de texto, se borra al terminar y no se envía.',
        'Internet: para consultar los datos públicos.',
      ],
    ],
  },
  {
    titulo: '6. Estadísticas y fallos (opcionales)',
    bloques: [
      'Si activas «Ayudar a mejorar Mirador», enviamos:',
      [
        'a PostHog (Estados Unidos): qué pestañas abres y cuándo se abre o se cierra la app, junto con datos técnicos del teléfono (modelo, versión de Android, versión de la app, idioma) y un identificador al azar. No creamos perfiles de personas ni grabamos tu pantalla.',
        'a Firebase Crashlytics (Google): informes de fallos con datos técnicos del teléfono y un identificador de instalación.',
      ],
      'Si lo apagas, dejamos de enviar, tu teléfono cambia el identificador y se borran los informes de fallos que no se habían enviado. Estos datos no incluyen tu nombre ni tu teléfono, por eso no podemos saber cuáles son tuyos; aun así, si quieres que borremos lo que podamos, escribe a datos@cerkya.com.',
    ],
  },
  {
    titulo: '7. Reconocimiento de texto de Google',
    bloques: [
      'Para leer el registro sanitario de una caja, Mirador usa el reconocimiento de texto en el teléfono de Google (ML Kit). El texto se lee en tu teléfono. Según Google, esta herramienta puede enviar a Google datos técnicos de uso, como el modelo del teléfono, la versión de la app y un identificador de instalación, sin las fotos. No hay un interruptor en Mirador para esto: evítalo no usando esa función.',
    ],
  },
  {
    titulo: '8. Datos públicos que muestra Mirador',
    bloques: [
      'Los datos de empresas, contratos, multas, medicinas y prestadores de salud vienen de registros públicos. Mirador no guarda cédulas de personas naturales ni números de contacto de representantes legales. Sí guarda y puede mostrar nombres de personas naturales que aparecen en esos registros públicos, como comerciantes o contratistas. Si aparece información tuya y quieres pedir una corrección, escríbenos y te indicamos la fuente que debes contactar.',
    ],
  },
  {
    titulo: '9. Apoyo voluntario',
    bloques: [
      'La pantalla «Apoya a Mirador» muestra una llave Bre-B para que envíes un aporte desde tu banco. El pago no pasa por Mirador y no vemos tus datos bancarios. El dinero llega a la cuenta personal de quien hace Mirador, no a una empresa, y no es una donación con certificado para impuestos.',
    ],
  },
  {
    titulo: '10. Quiénes son los proveedores',
    bloques: [
      'Alojamiento y base de datos: netcup GmbH (Alemania). Protección de red: Cloudflare. Estadísticas (opcional): PostHog. Informes de fallos (opcional): Google Firebase Crashlytics. Reconocimiento de texto: Google ML Kit. No vendemos datos ni mostramos publicidad.',
    ],
  },
  {
    titulo: '11. Tus derechos (Ley 1581 de 2012)',
    bloques: [
      'Puedes conocer, actualizar, corregir y pedir la supresión de tus datos, y revocar tu autorización, escribiendo a datos@cerkya.com. Respondemos en los plazos de la ley. Si no estás de acuerdo con la respuesta puedes acudir a la Superintendencia de Industria y Comercio.',
    ],
  },
  {
    titulo: '12. Menores de edad',
    bloques: [
      'Mirador está pensada para personas mayores de 18 años y no recoge a propósito datos de menores.',
    ],
  },
  {
    titulo: '13. Cambios',
    bloques: [
      'Si cambiamos esta política, publicaremos la nueva versión en esta página con su fecha.',
    ],
  },
];
