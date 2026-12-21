const tullaveTitulo = 'Recargar TuLlave';
const tullaveFilaDetalle = 'Desde tu celular';
const tullaveFilaVer = 'Ver';

const tullavePasosTitulo = 'Cómo recargar';
const tullavePasos = [
  'Recarga desde tu celular con la app Smart One (con una cuenta TuyaPay) '
      'o con Maas.',
  r'La recarga mínima es de $9.000. Maas cobra $200.',
  'El saldo puede tardar hasta 30 minutos en llegar al sistema.',
  'Si tu celular no tiene NFC, activa la recarga en la taquilla de una '
      'estación o en el validador de un bus del SITP.',
];

const tullaveEnlacesTitulo = 'Enlaces';

/// Said when the phone cannot open [url]: the address to type instead.
String tullaveNoAbrio(String url) =>
    'No pudimos abrir la página. Escribe ${Uri.parse(url).host} en tu '
    'navegador.';

/// A link row on the TuLlave screen: what it says and where it goes.
typedef TuLlaveEnlace = ({String titulo, String detalle, String url});

const tullaveEnlaces = <TuLlaveEnlace>[
  (
    titulo: 'Recargar con Maas en la web',
    detalle: 'recargasweb.tullaveplus.gov.co',
    url: 'https://recargasweb.tullaveplus.gov.co/',
  ),
  (
    titulo: 'Página de Maas',
    detalle: 'maasapp.co',
    url: 'https://www.maasapp.co',
  ),
  (
    titulo: 'Página oficial de TransMilenio',
    detalle: 'Cómo recargar la tarjeta TuLlave desde el celular',
    url:
        'https://www.transmilenio.gov.co/viaje-en-transmi/medios-de-pago/'
        'como-recargar-la-tarjeta-tullave-desde-el-celular',
  ),
];
