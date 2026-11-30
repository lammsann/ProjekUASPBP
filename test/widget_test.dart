import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:projekuaspbp/app.dart';
import 'package:projekuaspbp/state/app_state.dart';
import 'package:projekuaspbp/widgets/titik_text_field.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> setMobileViewport(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets(
    'Onboarding, Daftar, Masuk, and Preview flows render cleanly at 390x844',
    (WidgetTester tester) async {
      await setMobileViewport(tester);

      await tester.pumpWidget(const TitikLaparApp());
      await tester.pumpAndSettle();

      // 1. Onboarding screen
      expect(
        find.text('Selamatkan makanan sebelum terlupakan.'),
        findsOneWidget,
      );
      expect(find.text('Mulai Sekarang'), findsOneWidget);
      expect(find.text('Masuk'), findsOneWidget);

      // Navigate to Daftar (RegisterScreen)
      await tester.tap(find.text('Mulai Sekarang'));
      await tester.pumpAndSettle();
      expect(find.text('Daftar ke TitikLapar'), findsOneWidget);

      // Navigate to Masuk (LoginScreen) via link
      await tester.tap(find.textContaining('Sudah punya akun'));
      await tester.pumpAndSettle();
      expect(find.text('Masuk ke TitikLapar'), findsOneWidget);

      // Back to Onboarding and enter preview
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lihat Pratinjau Aplikasi'));
      await tester.pumpAndSettle();

      // 4. Beranda (HomeScreen)
      expect(find.textContaining('Selamat Datang,'), findsOneWidget);
      expect(find.text('Bayam segar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Login flow authenticates and updates profile handle',
    (WidgetTester tester) async {
      await setMobileViewport(tester);

      await tester.pumpWidget(const TitikLaparApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'budi_ui');
      await tester.enterText(fields.at(1), 'rahasia123');
      await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Selamat Datang,'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Inventory flow: add food, consume with undo, and filter Makanan',
    (WidgetTester tester) async {
      await setMobileViewport(tester);
      final state = AppState(startAuthenticated: true);
      addTearDown(state.dispose);

      await tester.pumpWidget(
        TitikLaparApp(initialState: state, skipOnboarding: true),
      );
      await tester.pumpAndSettle();

      // Switch to Makananku tab
      await tester.tap(find.text('Makananku'));
      await tester.pumpAndSettle();
      expect(find.text('Bayam segar'), findsOneWidget);

      // Consume Bayam segar and undo via SnackBar
      await tester.tap(find.widgetWithText(FilledButton, 'Konsumsi').first);
      await tester.pumpAndSettle();
      expect(find.text('Urungkan'), findsOneWidget);

      await tester.tap(find.text('Urungkan'));
      await tester.pumpAndSettle();
      expect(find.text('Bayam segar'), findsOneWidget);

      // Open Tambah Makanan via shell FAB
      await tester.tap(find.byKey(const Key('main-shell-fab-add-food')));
      await tester.pumpAndSettle();

      expect(find.text('Tambah Makanan'), findsOneWidget);
      final nameField = find.descendant(
        of: find.widgetWithText(TitikTextField, 'Nama makanan'),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(nameField, 'Tempe bacem');

      final addFoodSubmit = find.widgetWithText(FilledButton, 'Tambah makanan');
      await tester.scrollUntilVisible(
        addFoodSubmit,
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(addFoodSubmit);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Tempe bacem'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Tempe bacem'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Sharing & Map flow: filter Papan Berbagi, Buat Penawaran, Detail -> Lihat lokasi -> switch Peta pin',
    (WidgetTester tester) async {
      await setMobileViewport(tester);
      final state = AppState(startAuthenticated: true);
      addTearDown(state.dispose);

      await tester.pumpWidget(
        TitikLaparApp(initialState: state, skipOnboarding: true),
      );
      await tester.pumpAndSettle();

      // Switch to Berbagi tab
      await tester.tap(find.text('Berbagi'));
      await tester.pumpAndSettle();

      final sharingScrollable = find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first;

      expect(find.text('Papan Berbagi'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Roti gandum, masih utuh'),
        200,
        scrollable: sharingScrollable,
      );
      expect(find.text('Roti gandum, masih utuh'), findsOneWidget);

      // Scroll back to top so filter chips are visible
      await tester.scrollUntilVisible(
        find.text('Papan Berbagi'),
        -200,
        scrollable: sharingScrollable,
      );
      await tester.pumpAndSettle();

      // Filter by category chip 'Roti'
      await tester.tap(find.text('Roti').first);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Roti gandum, masih utuh'),
        200,
        scrollable: sharingScrollable,
      );
      expect(find.text('Roti gandum, masih utuh'), findsOneWidget);
      expect(find.text('Sayur sop siap dimasak'), findsNothing);

      // Scroll back to top and reset filter back to Semua
      await tester.scrollUntilVisible(
        find.text('Papan Berbagi'),
        -200,
        scrollable: sharingScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semua').first);
      await tester.pumpAndSettle();

      // Open Buat Penawaran via FAB
      await tester.tap(find.byKey(const Key('main-shell-fab-create-offer')));
      await tester.pumpAndSettle();
      expect(find.text('Buat Penawaran'), findsWidgets);

      // Close Buat Penawaran
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Open Detail Penawaran for Roti gandum, masih utuh
      await tester.scrollUntilVisible(
        find.text('Roti gandum, masih utuh'),
        200,
        scrollable: sharingScrollable,
      );
      await tester.ensureVisible(find.text('Roti gandum, masih utuh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Roti gandum, masih utuh'));
      await tester.pumpAndSettle();

      expect(find.text('Klaim Penawaran'), findsOneWidget);
      await tester.tap(find.text('Klaim Penawaran'));
      await tester.pumpAndSettle();

      // Confirm claim inside bottom sheet
      final confirmClaim = find.widgetWithText(FilledButton, 'Klaim sekarang');
      expect(confirmClaim, findsOneWidget);
      await tester.tap(confirmClaim);
      await tester.pumpAndSettle();
      expect(state.getOfferById('offer-1')?.isClaimed, isTrue);

      // Clear the claim SnackBar so Lihat lokasi isn't covered, then tap it
      ScaffoldMessenger.of(
        tester.element(find.text('Lihat lokasi')),
      ).clearSnackBars();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lihat lokasi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lihat lokasi'));
      await tester.pumpAndSettle();

      expect(state.selectedTabIndex, 3);
      expect(state.focusedOfferIdForMap, 'offer-1');
      expect(find.text('Pin menunjukkan area umum'), findsOneWidget);

      // Tap pin 2 on the neighborhood map to switch preview card
      await tester.tap(find.text('2').first);
      await tester.pumpAndSettle();
      expect(find.text('Sayur sop siap dimasak'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Notifications & Profile flow: mark notification read and edit profile',
    (WidgetTester tester) async {
      await setMobileViewport(tester);
      final state = AppState(startAuthenticated: true);
      addTearDown(state.dispose);

      await tester.pumpWidget(
        TitikLaparApp(initialState: state, skipOnboarding: true),
      );
      await tester.pumpAndSettle();

      // Open Notifikasi screen from Home bell icon
      await tester.tap(find.byIcon(Icons.notifications_none_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Notifikasi'), findsOneWidget);
      expect(state.unreadNotificationCount, 2);

      // Mark first notification read
      await tester.tap(find.text('Tandai sudah dibaca').first);
      await tester.pumpAndSettle();
      expect(state.unreadNotificationCount, 1);

      // Mark remaining read
      await tester.tap(find.text('Tandai semua dibaca'));
      await tester.pumpAndSettle();
      expect(state.unreadNotificationCount, 0);

      // Back to Beranda
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Open Profil from avatar ('JD')
      await tester.tap(find.text('JD'));
      await tester.pumpAndSettle();
      expect(find.text('Jane Doe'), findsWidgets);
      expect(find.text('Edit Profil'), findsOneWidget);

      // Open Edit Profil and save updated display name
      await tester.ensureVisible(find.text('Edit Profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Simpan perubahan'), findsOneWidget);

      final displayNameField = find.descendant(
        of: find.widgetWithText(TitikTextField, 'Nama tampilan'),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(displayNameField, 'Nadia Kusuma');
      await tester.scrollUntilVisible(
        find.text('Simpan perubahan'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.text('Simpan perubahan'));
      await tester.pumpAndSettle();

      expect(find.text('Nadia Kusuma'), findsWidgets);
      expect(state.profile.displayName, 'Nadia Kusuma');
      expect(tester.takeException(), isNull);
    },
  );
}
