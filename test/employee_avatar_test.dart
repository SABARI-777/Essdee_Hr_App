import 'dart:typed_data';

import 'package:essdee_hr/models/models.dart';
import 'package:essdee_hr/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a photo is decoded at the size drawn, not its full size', (tester) async {
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final employee = Employee(id: 'E1', name: 'Asha', designation: '', photo: Uint8List(8));
    await tester.pumpWidget(MaterialApp(home: EmployeeAvatar(employee: employee, radius: 20)));

    final image = tester.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage;
    expect(image, isA<ResizeImage>());
    expect((image! as ResizeImage).width, 120); // 40 dp x 3
  });
}
