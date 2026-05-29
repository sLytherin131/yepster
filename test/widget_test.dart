import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yepster/core/constants/app_constants.dart';
import 'package:yepster/features/auth/presentation/login_screen.dart';

void main() {
  testWidgets('Login screen shows branding and register link',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: LoginScreen(),
      ),
    );

    expect(find.text(AppConstants.appName), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Belum punya akun? Daftar'), findsOneWidget);
  });
}
