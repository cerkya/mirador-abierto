const municipioTitle = 'Tu municipio';
const municipioAyuda =
    'Lo usamos para llenar el municipio en Obras y en Clínicas. Allá lo '
    'puedes cambiar o borrar para una búsqueda.';
const municipioActualTitle = 'Ahora';
const municipioBuscarLabel = 'Busca tu municipio';
const municipioBuscarPlaceholder = 'Ej.: Pasto';
const municipioUbicacionBoton = 'Usar mi ubicación';
const municipioUbicacionNota =
    'Buscamos el municipio más cercano en tu celular. Guardamos solo el '
    'municipio, nunca tu ubicación.';
const municipioAbrirAjustes = 'Abrir ajustes';
const municipioUbicandoMessage = 'Buscando dónde estás… un momento.';
const municipioCercaTitle = 'Cerca de ti';
const municipioSugerenciaNo = 'No, gracias';
const municipioFuente = 'Lista de municipios: DIVIPOLA del DANE.';

String municipioUbicadoMessage(String etiqueta) =>
    'Listo. Tu municipio es $etiqueta. Si no es, búscalo arriba.';

String municipioSinResultados(String texto) =>
    'No encontramos “${texto.trim()}”. Revisa cómo se escribe.';

String municipioSugerenciaTitulo(String nombre) => '¿Estás en $nombre?';

String municipioSugerenciaDetalle(String etiqueta) =>
    'Tu celular está cerca de $etiqueta. Si es tu municipio, lo usamos en '
    'Obras y en Clínicas. Tu ubicación no sale del celular.';

String municipioSugerenciaUsar(String nombre) => 'Usar $nombre';
