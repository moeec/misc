import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voice_chat_app/state/settings_controller.dart';
import 'package:voice_chat_app/widgets/app_bottom_nav.dart';

void main() {
  const List<NavItem> items = <NavItem>[
    NavItem(icon: Icons.home_outlined, label: 'Home'),
    NavItem(icon: Icons.search_rounded, label: 'Search'),
    NavItem(icon: Icons.favorite_border_rounded, label: 'Likes'),
    NavItem(icon: Icons.person_outline_rounded, label: 'Profile'),
  ];

  testWidgets('bottom nav shows every tab and reports taps', (tester) async {
    int tapped = -1;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppBottomNav(
            items: items,
            currentIndex: 0,
            onTap: (int index) => tapped = index,
          ),
        ),
      ),
    );

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Likes'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    await tester.tap(find.text('Likes'));
    expect(tapped, 2);
  });

  test('theme preference survives a reload', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final SettingsController first = SettingsController();
    await first.load();
    expect(first.themeMode, ThemeMode.system);

    await first.setDarkMode(true);
    expect(first.themeMode, ThemeMode.dark);

    final SettingsController second = SettingsController();
    await second.load();
    expect(second.themeMode, ThemeMode.dark);
  });
}
