// Draws the office and the catalogue pictures to PNG files, for looking at.
//   OUT=/some/folder flutter test tool/render_office_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kap/theme/moat.dart';
import 'package:kap/widgets/office.dart';

const items = [
  'lamp',
  'plant',
  'textbook',
  'rug',
  'clock',
  'fax',
  'bookshelf',
  'armchair',
  'terminal',
  'painting',
  'globe',
  'train', //
];
const byLevel = [2, 4, 7, 9, 12];

void main() {
  testWidgets('render', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1;
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: ColoredBox(
            color: Moat.desk,
            child: Column(
              children: [
                for (final row in [
                  [0, 1, 2],
                  [3, 4, 5],
                ])
                  Row(
                    children: [
                      for (final n in row)
                        SizedBox(
                          width: 500,
                          height: 430,
                          child: n == 5
                              ? const OfficeView(level: 1, owned: {})
                              : OfficeView(
                                  level: n + 1,
                                  owned: items.take(byLevel[n]).toSet(),
                                  certificates: n,
                                ),
                        ),
                    ],
                  ),
                Row(
                  children: [
                    for (final i in items)
                      Container(
                        margin: const EdgeInsets.all(8),
                        color: Moat.card,
                        child: ItemPicture(item: i),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final img = await boundary.toImage();
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(
        '${Platform.environment['OUT'] ?? '.'}/office.png',
      ).writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
