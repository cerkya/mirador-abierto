import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/ui/horario_tag.dart';
import 'package:mirador/src/ui/mirador_card.dart';
import 'package:mirador/src/ui/mirador_header.dart';
import 'package:mirador/src/ui/mirador_segmented_control.dart';
import 'package:mirador/src/ui/mirador_tab_bar.dart';
import 'package:mirador/src/ui/mirador_theme.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';
import 'package:mirador/src/ui/mirador_top_bar.dart';

const _items = [
  MiradorTabItem(label: 'Hoy', icon: CkIcons.home),
  MiradorTabItem(label: 'Moverme', icon: CkIcons.navigation),
  MiradorTabItem(label: 'Mercado', icon: CkIcons.shoppingBag),
];

Widget _host(
  Widget child, {
  ThemeData? theme,
  EdgeInsets inset = EdgeInsets.zero,
}) => MaterialApp(
  theme: theme ?? MiradorTheme.light,
  home: MediaQuery(
    data: MediaQueryData(viewPadding: inset, padding: inset),
    child: Scaffold(body: child),
  ),
);

void main() {
  testWidgets('the selected tab pill fills its slot', (tester) async {
    await tester.pumpWidget(
      _host(
        Align(
          alignment: Alignment.bottomCenter,
          child: MiradorTabBar(
            items: _items,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    final slot = tester.getSize(find.byKey(const ValueKey('tab-Hoy')));
    final pill = tester.getSize(find.byKey(const ValueKey('tab-pill-Hoy')));
    expect(pill.width, greaterThanOrEqualTo(slot.width - 8));
    expect(pill.height, 56);
  });

  testWidgets('the tab bar marks only the selected tab and reports taps', (
    tester,
  ) async {
    var selected = 0;
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (_, setState) => Align(
            alignment: Alignment.bottomCenter,
            child: MiradorTabBar(
              items: _items,
              selectedIndex: selected,
              onSelected: (i) => setState(() => selected = i),
            ),
          ),
        ),
      ),
    );
    Matcher tab(String label, {required bool selected}) => matchesSemantics(
      label: label,
      isButton: true,
      isSelected: selected,
      hasSelectedState: true,
      isInMutuallyExclusiveGroup: true,
      hasTapAction: true,
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('tab-Hoy'))),
      tab('Hoy', selected: true),
    );
    await tester.tap(find.byKey(const ValueKey('tab-Mercado')));
    await tester.pump();
    expect(selected, 2);
    expect(
      tester.getSemantics(find.byKey(const ValueKey('tab-Mercado'))),
      tab('Mercado', selected: true),
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('tab-Hoy'))),
      tab('Hoy', selected: false),
    );
    handle.dispose();
  });

  testWidgets('the tab bar is a dark 68 tall bar with a white selected pill', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Align(
          alignment: Alignment.bottomCenter,
          child: MiradorTabBar(
            items: _items,
            selectedIndex: 1,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    final bar = tester.getSize(
      find
          .descendant(
            of: find.byType(MiradorTabBar),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(bar.height, 68);
    final label = tester.widget<Text>(find.text('Moverme'));
    expect(label.style!.fontSize, 12.5);
    expect(label.style!.fontWeight, FontWeight.w600);
    expect(label.style!.color, const Color(0xFF0B1524));
    expect(
      tester.widget<Text>(find.text('Hoy')).style!.fontWeight,
      FontWeight.w400,
    );
    final barBox = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(MiradorTabBar),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(
      (barBox.decoration! as BoxDecoration).color,
      const Color(0xFF0B1524),
    );
    expect(
      (barBox.decoration! as BoxDecoration).borderRadius,
      BorderRadius.circular(22),
    );
    final left = tester.getTopLeft(find.byType(MiradorTabBar)).dx;
    final inner = tester
        .getTopLeft(
          find
              .descendant(
                of: find.byType(MiradorTabBar),
                matching: find.byType(Container),
              )
              .first,
        )
        .dx;
    expect(inner - left, 12);
    final pill = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byKey(const ValueKey('tab-Moverme')),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect((pill.decoration as BoxDecoration).color, const Color(0xFFFFFFFF));
  });

  testWidgets('the tab bar clears the system navigation inset', (tester) async {
    Future<double> bottomGap(EdgeInsets inset) async {
      await tester.pumpWidget(
        _host(
          Align(
            alignment: Alignment.bottomCenter,
            child: MiradorTabBar(
              items: _items,
              selectedIndex: 0,
              onSelected: (_) {},
            ),
          ),
          inset: inset,
        ),
      );
      final view = tester.view.physicalSize / tester.view.devicePixelRatio;
      final pill = find
          .descendant(
            of: find.byType(MiradorTabBar),
            matching: find.byType(Container),
          )
          .first;
      return view.height - tester.getRect(pill).bottom;
    }

    final flat = await bottomGap(EdgeInsets.zero);
    final inset = await bottomGap(const EdgeInsets.only(bottom: 48));
    expect(flat, 14);
    expect(inset, 54);
  });

  testWidgets('the top bar has 44 px targets, tooltips and an optional badge', (
    tester,
  ) async {
    final taps = <String>[];
    await tester.pumpWidget(
      _host(
        MiradorTopBar(
          avisosUnread: true,
          onListen: () => taps.add('listen'),
          onAvisos: () => taps.add('avisos'),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('mirador-badge')), findsOneWidget);
    expect(find.byTooltip('Avisos'), findsOneWidget);
    expect(find.byTooltip('Ajustes'), findsNothing);
    for (final tooltip in ['Avisos']) {
      final size = tester.getSize(
        find
            .descendant(
              of: find.byTooltip(tooltip),
              matching: find.byType(InkWell),
            )
            .first,
      );
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
    }
    final escuchar = tester.widget<Text>(find.text('Escuchar'));
    expect(escuchar.style!.color, MiradorTheme.lightScheme.textPrimary);
    await tester.tap(find.text('Escuchar'));
    await tester.tap(find.byTooltip('Avisos'));
    expect(taps, ['listen', 'avisos']);
  });

  testWidgets('without unread avisos there is no badge', (tester) async {
    await tester.pumpWidget(
      _host(MiradorTopBar(onListen: () {}, onAvisos: () {})),
    );
    expect(find.byKey(const ValueKey('mirador-badge')), findsNothing);
  });

  testWidgets('the header is a 38 px bold tight left aligned title', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const MiradorHeader(title: 'Hoy', subtitle: 'Martes 1 de diciembre'),
      ),
    );
    final title = tester.widget<Text>(find.text('Hoy'));
    expect(title.style!.fontSize, 38);
    expect(title.style!.fontWeight, FontWeight.w700);
    expect(title.style!.letterSpacing, closeTo(-38 * 0.035, 0.001));
    expect(title.textAlign, TextAlign.left);
    expect(find.text('Martes 1 de diciembre'), findsOneWidget);
  });

  testWidgets('the segmented control is 44 tall and selects', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (_, setState) => MiradorSegmentedControl(
            labels: const ['Empresa', 'Medicina'],
            selectedIndex: selected,
            onSelected: (i) => setState(() => selected = i),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(MiradorSegmentedControl)).height, 44);
    await tester.tap(find.text('Medicina'));
    await tester.pump();
    expect(selected, 1);
  });

  testWidgets('the card and the Horario tag render their content', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const MiradorCard(
          padding: EdgeInsets.all(16),
          child: Row(children: [Text('Calle 72'), HorarioTag()]),
        ),
      ),
    );
    expect(find.text('Calle 72'), findsOneWidget);
    expect(find.text('Horario'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(ShaderMask), findsNothing);
  });

  for (final (name, theme, ck, tokens) in [
    (
      'Claro',
      MiradorTheme.light,
      MiradorTheme.lightScheme,
      MiradorTokens.light,
    ),
    ('Oscuro', MiradorTheme.dark, MiradorTheme.darkScheme, MiradorTokens.dark),
  ]) {
    testWidgets('$name theme exposes the matching tokens tokens', (
      tester,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
          theme: theme,
        ),
      );
      expect(context.ck, ck);
      expect(context.mirador, tokens);
      expect(Theme.of(context).scaffoldBackgroundColor, ck.bg);
      expect(Theme.of(context).textTheme.bodyMedium!.fontFamily, 'Geist');
      expect(
        Theme.of(context).textTheme.bodyMedium!.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    });
  }
}
