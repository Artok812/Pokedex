import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:Pokedex/models/evolution_chain.dart';
import 'package:Pokedex/models/pokemon.dart';
import 'package:Pokedex/widgets/interactive_evolution_graph.dart';

void main() {
  testWidgets('InteractiveEvolutionGraph renders radial nodes and responds to drag, zoom, and tap', (tester) async {
    int? selectedId;
    String? selectedName;

    // Create an evolution tree with a branched structure (e.g. Eevee -> Vaporeon, Jolteon, Flareon)
    final rootNode = EvolutionNode(
      pokemon: PokemonListItem(name: 'eevee', url: 'https://pokeapi.co/api/v2/pokemon/133/'),
      evolutionDetails: [],
      evolvesTo: [
        EvolutionNode(
          pokemon: PokemonListItem(name: 'vaporeon', url: 'https://pokeapi.co/api/v2/pokemon/134/'),
          evolutionDetails: [
            {'item': {'name': 'water-stone'}}
          ],
          evolvesTo: [],
        ),
        EvolutionNode(
          pokemon: PokemonListItem(name: 'jolteon', url: 'https://pokeapi.co/api/v2/pokemon/135/'),
          evolutionDetails: [
            {'item': {'name': 'thunder-stone'}}
          ],
          evolvesTo: [],
        ),
        EvolutionNode(
          pokemon: PokemonListItem(name: 'flareon', url: 'https://pokeapi.co/api/v2/pokemon/136/'),
          evolutionDetails: [
            {'item': {'name': 'fire-stone'}}
          ],
          evolvesTo: [],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InteractiveEvolutionGraph(
            rootNode: rootNode,
            currentPokemonId: 133,
            currentPokemonName: 'eevee',
            onSelectPokemon: (id, name) {
              selectedId = id;
              selectedName = name;
            },
            getNodeDisplayName: (node, _) => node.pokemon.name.toUpperCase(),
            getEvolutionMethod: (_) => 'use Stone',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify all nodes are present
    expect(find.text('EEVEE'), findsOneWidget);
    expect(find.text('VAPOREON'), findsOneWidget);
    expect(find.text('JOLTEON'), findsOneWidget);
    expect(find.text('FLAREON'), findsOneWidget);

    // Verify guidance badge and zoom controls are rendered
    expect(find.text('Drag nodes • Pinch to zoom'), findsOneWidget);
    expect(find.byTooltip('Zoom in'), findsOneWidget);
    expect(find.byTooltip('Zoom out'), findsOneWidget);
    expect(find.byTooltip('Reset view and positions'), findsOneWidget);

    // Verify tapping on a non-current node selects it
    await tester.tap(find.text('VAPOREON'));
    await tester.pumpAndSettle();
    expect(selectedId, 134);
    expect(selectedName, 'vaporeon');

    // Verify dragging a node updates position without errors
    final flareonFinder = find.text('FLAREON');
    final initialOffset = tester.getCenter(flareonFinder);
    await tester.drag(flareonFinder, const Offset(60, 40));
    await tester.pumpAndSettle();
    final newOffset = tester.getCenter(flareonFinder);
    expect(newOffset.dx, isNot(equals(initialOffset.dx)));

    // Verify clicking reset layout restores initial position
    await tester.tap(find.byTooltip('Reset view and positions'));
    await tester.pumpAndSettle();
    final resetOffset = tester.getCenter(flareonFinder);
    expect((resetOffset - initialOffset).distance, lessThan(2.0));
  });

  testWidgets('InteractiveEvolutionGraph handles stage-3 branches and isolates gestures inside PageView + ScrollView', (tester) async {
    final pageController = PageController();
    final scrollController = ScrollController();

    final rootNode = EvolutionNode(
      pokemon: PokemonListItem(name: 'charmander', url: 'https://pokeapi.co/api/v2/pokemon/4/'),
      evolutionDetails: [],
      evolvesTo: [
        EvolutionNode(
          pokemon: PokemonListItem(name: 'charmeleon', url: 'https://pokeapi.co/api/v2/pokemon/5/'),
          evolutionDetails: [{'min_level': 16, 'trigger': {'name': 'level-up'}}],
          evolvesTo: [
            EvolutionNode(
              pokemon: PokemonListItem(name: 'charizard', url: 'https://pokeapi.co/api/v2/pokemon/6/'),
              evolutionDetails: [{'min_level': 36, 'trigger': {'name': 'level-up'}}],
              evolvesTo: [
                EvolutionNode(
                  pokemon: PokemonListItem(name: 'charizard-mega-x', url: 'https://pokeapi.co/api/v2/pokemon/10034/'),
                  evolutionDetails: [{'custom_method': 'Mega Evolve'}],
                  evolvesTo: [],
                ),
                EvolutionNode(
                  pokemon: PokemonListItem(name: 'charizard-mega-y', url: 'https://pokeapi.co/api/v2/pokemon/10035/'),
                  evolutionDetails: [{'custom_method': 'Mega Evolve'}],
                  evolvesTo: [],
                ),
              ],
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 800,
            child: PageView(
              controller: pageController,
              children: [
                SingleChildScrollView(
                  controller: scrollController,
                  child: Column(
                    children: [
                      const SizedBox(height: 100),
                      InteractiveEvolutionGraph(
                        rootNode: rootNode,
                        currentPokemonId: 4,
                        currentPokemonName: 'charmander',
                        onSelectPokemon: (_, __) {},
                        getNodeDisplayName: (n, _) => n.pokemon.name.toUpperCase(),
                        getEvolutionMethod: (_) => 'Lvl',
                      ),
                      const SizedBox(height: 600),
                    ],
                  ),
                ),
                const Center(child: Text('MOVES TAB')),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Verify both stage-3 Mega branches are laid out cleanly & symmetrically
    final megaXPos = tester.getCenter(find.text('CHARIZARD-MEGA-X'));
    final megaYPos = tester.getCenter(find.text('CHARIZARD-MEGA-Y'));
    expect(megaXPos.dx, closeTo(megaYPos.dx, 0.1));
    expect(megaYPos.dy, greaterThan(megaXPos.dy + 40.0));

    // Scroll down slightly so ScrollView can move both up and down
    scrollController.jumpTo(60.0);
    await tester.pump();

    // Dragging Charmander horizontally & vertically must move node, NOT swipe PageView or scroll ScrollView
    final charBeforeV = tester.getCenter(find.text('CHARMANDER'));
    await tester.drag(find.text('CHARMANDER'), const Offset(0, -60));
    await tester.pump();
    final charAfterV = tester.getCenter(find.text('CHARMANDER'));
    expect((charAfterV.dy - charBeforeV.dy).abs(), greaterThan(30.0));
    expect(scrollController.offset, 60.0);

    final charBeforeH = tester.getCenter(find.text('CHARMANDER'));
    await tester.drag(find.text('CHARMANDER'), const Offset(-60, 0));
    await tester.pump();
    final charAfterH = tester.getCenter(find.text('CHARMANDER'));
    expect((charAfterH.dx - charBeforeH.dx).abs(), greaterThan(30.0));
    expect(pageController.page, 0.0);

    // Panning empty canvas horizontally & vertically must pan canvas, NOT swipe PageView or scroll ScrollView
    final graphCenter = tester.getCenter(find.byType(InteractiveEvolutionGraph));
    final charBeforePan = tester.getCenter(find.text('CHARMANDER'));
    await tester.dragFrom(graphCenter + const Offset(0, -100), const Offset(-80, -60));
    await tester.pump();
    final charAfterPan = tester.getCenter(find.text('CHARMANDER'));
    expect((charAfterPan.dx - charBeforePan.dx).abs(), greaterThan(20.0));
    expect(pageController.page, 0.0);
    expect(scrollController.offset, 60.0);

    // Reset layout cleanly
    await tester.tap(find.byTooltip('Reset view and positions'));
    await tester.pump();

    // Verify 2-finger pinch zoom IN (even when finger 1 starts on a node and finger 2 lands slightly later)
    final p1Initial = tester.getCenter(find.text('CHARMANDER'));
    final p2Initial = p1Initial + const Offset(40, 0);
    final spreadBefore = (tester.getCenter(find.text('CHARMELEON')) - tester.getCenter(find.text('CHARMANDER'))).distance;

    final g1 = await tester.startGesture(p1Initial, pointer: 10);
    await tester.pump(const Duration(milliseconds: 50));
    final g2 = await tester.startGesture(p2Initial, pointer: 11);
    await tester.pump();

    // Spread fingers wide apart (8x span) to zoom far beyond 2.5x without clamping
    for (int step = 1; step <= 8; step++) {
      await g1.moveBy(const Offset(-25, 0));
      await g2.moveBy(const Offset(25, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g1.up();
    await g2.up();
    await tester.pump();

    final spreadAfterPinchIn = (tester.getCenter(find.text('CHARMELEON')) - tester.getCenter(find.text('CHARMANDER'))).distance;
    expect(spreadAfterPinchIn, greaterThan(spreadBefore * 3.0));
    expect(pageController.page, 0.0);
    expect(scrollController.offset, 60.0);

    // Verify 2-finger pinch zoom OUT far below 0.4x without clamping
    await tester.tap(find.byTooltip('Reset view and positions'));
    await tester.pump();
    final g3 = await tester.startGesture(graphCenter + const Offset(-140, 0), pointer: 12);
    final g4 = await tester.startGesture(graphCenter + const Offset(140, 0), pointer: 13);
    await tester.pump();
    for (int step = 1; step <= 10; step++) {
      await g3.moveBy(const Offset(13, 0));
      await g4.moveBy(const Offset(-13, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g3.up();
    await g4.up();
    await tester.pump();

    final spreadAfterPinchOut = (tester.getCenter(find.text('CHARMELEON')) - tester.getCenter(find.text('CHARMANDER'))).distance;
    expect(spreadAfterPinchOut, lessThan(spreadBefore * 0.35));
    expect(pageController.page, 0.0);
    expect(scrollController.offset, 60.0);

    // Verify Zoom In / Zoom Out buttons also have no artificial cap
    await tester.tap(find.byTooltip('Reset view and positions'));
    await tester.pump();
    final spreadReset = (tester.getCenter(find.text('CHARMELEON')) - tester.getCenter(find.text('CHARMANDER'))).distance;
    for (int i = 0; i < 8; i++) {
      await tester.tap(find.byTooltip('Zoom in'));
      await tester.pump();
    }
    final spreadButtonMax = (tester.getCenter(find.text('CHARMELEON')) - tester.getCenter(find.text('CHARMANDER'))).distance;
    expect(spreadButtonMax, greaterThan(spreadReset * 4.0));

    for (int i = 0; i < 16; i++) {
      await tester.tap(find.byTooltip('Zoom out'));
      await tester.pump();
    }
    final spreadButtonMin = (tester.getCenter(find.text('CHARMELEON')) - tester.getCenter(find.text('CHARMANDER'))).distance;
    expect(spreadButtonMin, lessThan(spreadReset * 0.25));
  });
}
