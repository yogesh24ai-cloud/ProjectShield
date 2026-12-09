import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:frontend/main.dart' show ProjectShieldApp;
import 'package:frontend/dashboard_screen.dart';
import 'package:frontend/project_workspace_screen.dart';

void _noop() {}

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

  testWidgets('modern dashboard renders within a phone viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Dashboard(
          user: {'full_name': 'Test Student', 'email': 'student@example.test'},
          onLogout: _noop,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Good to see you, Test.'), findsOneWidget);
    expect(find.text('Risk insights'), findsOneWidget);
    expect(tester.takeException(), isNull);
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
