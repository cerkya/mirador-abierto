import 'package:core_ui/core_ui.dart';
import 'package:flutter/widgets.dart';

/// What a complaint is about, and the entity that handles it.
enum QuejaTema {
  salud(
    titulo: 'EPS o salud',
    subtitulo: 'Citas, medicinas, autorizaciones',
    icon: CkIcons.healthSafety,
    primero: 'tu EPS',
    destinatario: '[Nombre de tu EPS]',
    entidad: 'Superintendencia Nacional de Salud',
    canalUrl: 'https://www.supersalud.gov.co/es-co/atencion-ciudadano/pqrd',
    ejemploHechos: 'Me negaron la cita con el cardiólogo',
    ejemploPeticion: 'Que me asignen la cita en menos de 15 días',
  ),
  banco(
    titulo: 'Banco, crédito o seguro',
    subtitulo: 'Cobros, tarjetas, préstamos',
    icon: CkIcons.bank,
    primero: 'el banco o su defensor del consumidor financiero',
    destinatario: '[Nombre de tu banco o aseguradora]',
    entidad: 'Superintendencia Financiera de Colombia',
    canalUrl:
        'https://www.superfinanciera.gov.co/formulesuqueja/faces/registro/registro.xhtml',
    ejemploHechos: 'Me cobraron una cuota de manejo que no autoricé',
    ejemploPeticion: 'Que me devuelvan el cobro y me expliquen por qué',
  ),
  servicios(
    titulo: 'Luz, agua o gas',
    subtitulo: 'Facturas, cortes, daños',
    icon: CkIcons.bolt,
    primero: 'la empresa de servicios',
    destinatario: '[Nombre de tu empresa de servicios]',
    entidad: 'Superintendencia de Servicios Públicos Domiciliarios',
    canalUrl: 'https://www.superservicios.gov.co',
    ejemploHechos: 'La factura de luz me llegó el doble de lo normal',
    ejemploPeticion: 'Que revisen la factura y me corrijan el cobro',
  ),
  telecom(
    titulo: 'Internet, celular o televisión',
    subtitulo: 'Cobros, fallas, cambios de plan',
    icon: CkIcons.smartphone,
    primero: 'tu operador',
    destinatario: '[Nombre de tu operador]',
    entidad: 'Superintendencia de Industria y Comercio',
    canalUrl:
        'https://sedeelectronica.sic.gov.co/temas/proteccion-al-consumidor',
    ejemploHechos: 'Me cobran un plan que ya cancelé',
    ejemploPeticion: 'Que dejen de cobrarme y me devuelvan lo que pagué de más',
  ),
  compra(
    titulo: 'Una compra o garantía',
    subtitulo: 'Productos, tiendas, publicidad engañosa',
    icon: CkIcons.shoppingBag,
    primero: 'la tienda o la empresa',
    destinatario: '[Nombre de la tienda o empresa]',
    entidad: 'Superintendencia de Industria y Comercio',
    canalUrl:
        'https://sedeelectronica.sic.gov.co/temas/proteccion-al-consumidor',
    ejemploHechos: 'Compré una nevera y llegó dañada',
    ejemploPeticion: 'Que me la cambien o me devuelvan la plata',
  ),
  transporte(
    titulo: 'Transporte',
    subtitulo: 'Buses, taxis, cobros, mal servicio',
    icon: CkIcons.car,
    primero: 'la empresa de transporte',
    destinatario: '[Nombre de la empresa de transporte]',
    entidad: 'Superintendencia de Transporte',
    canalUrl:
        'https://sgdea.supertransporte.gov.co/ST.Correspondencia.Web/PQRSD/RadicadoMisional',
    ejemploHechos: 'El bus no se detuvo en mi paradero',
    ejemploPeticion: 'Que revisen lo que pasó y me respondan por escrito',
  ),
  obra(
    titulo: 'Una obra o un contrato público',
    subtitulo: 'Obras atrasadas, plata mal gastada',
    icon: CkIcons.locationCity,
    primero: 'la entidad que contrató',
    destinatario: '[Nombre de la entidad que contrató]',
    entidad: 'Contraloría General de la República',
    canalUrl: 'https://www.contraloria.gov.co',
    ejemploHechos: 'La obra del colegio lleva meses parada',
    ejemploPeticion: 'Que me digan por qué está atrasada y cuándo la terminan',
  ),
  funcionario(
    titulo: 'Un funcionario público',
    subtitulo: 'Maltrato, cobros indebidos',
    icon: CkIcons.userOff,
    primero: 'la entidad donde trabaja',
    destinatario: '[Nombre de la entidad donde trabaja]',
    entidad: 'Procuraduría General de la Nación',
    canalUrl: 'https://www.procuraduria.gov.co',
    ejemploHechos: 'Me pidieron plata por un trámite gratis',
    ejemploPeticion: 'Que investiguen y me respondan por escrito',
  ),
  policia(
    titulo: 'La Policía',
    subtitulo: 'Abuso, demora, mala atención',
    icon: CkIcons.shield,
    primero: 'la Policía Nacional',
    destinatario: 'Policía Nacional de Colombia',
    entidad: 'Procuraduría General de la Nación',
    canalUrl: 'https://www.procuraduria.gov.co',
    ejemploHechos: 'Llamé a la Policía y nunca llegó',
    ejemploPeticion: 'Que revisen lo que pasó y me respondan por escrito',
  );

  const QuejaTema({
    required this.titulo,
    required this.subtitulo,
    required this.icon,
    required this.primero,
    required this.destinatario,
    required this.entidad,
    required this.canalUrl,
    required this.ejemploHechos,
    required this.ejemploPeticion,
  });

  final String titulo;
  final String subtitulo;
  final IconData icon;
  final String primero;
  final String destinatario;
  final String entidad;
  final String canalUrl;
  final String ejemploHechos;
  final String ejemploPeticion;

  /// The official page where the person files the complaint.
  Uri get canal => Uri.parse(canalUrl);

  String get preguntaEntidad => switch (this) {
    salud => '¿A qué EPS le escribes?',
    banco => '¿A qué banco o aseguradora le escribes?',
    servicios => '¿A qué empresa de servicios le escribes?',
    telecom => '¿A qué operador le escribes?',
    compra => '¿A qué tienda o empresa le escribes?',
    transporte => '¿A qué empresa de transporte le escribes?',
    obra => '¿A qué entidad le escribes?',
    funcionario => '¿A qué entidad le escribes?',
    policia => '¿A quién le escribes?',
  };

  List<String> get sugerencias => switch (this) {
    salud => const [
      'Sanitas EPS',
      'Nueva EPS',
      'EPS Sura',
      'Compensar EPS',
      'Salud Total EPS',
      'Famisanar EPS',
    ],
    _ => const [],
  };
}
