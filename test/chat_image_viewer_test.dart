import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/screens/message/chat_image_viewer.dart';

void main() {
  const galleryChannel = MethodChannel('com.gosika.app/chat_gallery');

  testWidgets('tapping a chat image opens the viewer and saves it', (
    tester,
  ) async {
    final imageBytes = Uint8List.fromList([1, 2, 3]);

    var saveWasCalled = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(galleryChannel, (call) async {
          saveWasCalled = true;
          return 'content://media/external/images/1';
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(galleryChannel, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(
          body: Center(child: ChatImagePreview(imageBytes: imageBytes)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('View chat image'));
    await tester.pumpAndSettle();

    expect(find.text('Image'), findsOneWidget);
    await tester.tap(find.byTooltip('Save to Gallery'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(saveWasCalled, isTrue);
    expect(find.text('Image saved to Gallery'), findsOneWidget);
  });
}
