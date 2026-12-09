import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:frontend/main.dart';
import 'package:frontend/project_workspace_screen.dart';

void main() {
  testWidgets('ProjectShield app builds', (WidgetTester tester) async {
    const secureStorageChannel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, (call) async => null);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(secureStorageChannel, null),
    );

    await tester.pumpWidget(const ProjectShieldApp());
    await tester.pumpAndSettle();

    expect(find.byType(ProjectShieldApp), findsOneWidget);
  });

  testWidgets('workspace explains load failures and offers retry', (
    WidgetTester tester,
  ) async {
    const secureStorageChannel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, (call) async => null);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(secureStorageChannel, null),
    );

    await tester.pumpWidget(
      const MaterialApp(home: ProjectWorkspaceScreen(projectId: 42)),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(find.text('Unable to load project workspace'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
