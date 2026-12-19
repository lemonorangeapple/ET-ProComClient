import 'package:et_procom_client/src/theme/app_theme.dart';
import 'package:et_procom_client/src/ui/motion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'Motion primitives animate and settle cleanly at 450x700',
    (tester) async {
      tester.view.physicalSize = const Size(450, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var selected = 0;
      var expanded = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      StaggeredEntrance(
                        index: 0,
                        child: SlidingPillBar(
                          selectedIndex: selected,
                          segments: <SlidingPillSegment>[
                            SlidingPillSegment(
                              label: '社区版',
                              connectedDot: selected == 0,
                              onTap: () => setState(() => selected = 0),
                            ),
                            SlidingPillSegment(
                              label: 'Pro 版',
                              onTap: () => setState(() => selected = 1),
                            ),
                            SlidingPillSegment(
                              label: '陶瓦联机',
                              onTap: () => setState(() => selected = 2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      TactilePressScale(
                        child: FilledButton(
                          onPressed: () => setState(() => expanded = !expanded),
                          child: const Text('切换展开'),
                        ),
                      ),
                      SmoothExpand(
                        show: expanded,
                        child: const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text('展开内容'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).push(
                          buildMaterialYouRoute<void>(
                            const Scaffold(body: Center(child: Text('目标页面'))),
                          ),
                        ),
                        child: const Text('打开页面'),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Slide pill thumb across segments
      await tester.tap(find.text('陶瓦联机'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(selected, 2);

      // Expand & collapse SmoothExpand
      expect(find.text('展开内容'), findsNothing);
      await tester.tap(find.text('切换展开'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(find.text('展开内容'), findsOneWidget);

      // Shared-Axis X route transition
      await tester.tap(find.text('打开页面'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(find.text('目标页面'), findsOneWidget);
      Navigator.of(tester.element(find.text('目标页面'))).pop();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );
}
