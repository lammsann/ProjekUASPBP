import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:projekuaspbp/app.dart';
import 'package:projekuaspbp/models/food_item.dart';
import 'package:projekuaspbp/screens/inventory/makananku_screen.dart';
import 'package:projekuaspbp/screens/location/lokasi_tersimpan_screen.dart';
import 'package:projekuaspbp/screens/sharing/papan_berbagi_screen.dart';
import 'package:projekuaspbp/services/api_config.dart';
import 'package:projekuaspbp/services/session_storage.dart';
import 'package:projekuaspbp/state/app_state.dart';
import 'package:projekuaspbp/widgets/food_artwork.dart';
import 'package:projekuaspbp/widgets/titik_text_field.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    FoodArtwork.enableNetworkImages = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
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
    'Onboarding, ServerSettingsSheet, Register, Login, and Preview flows render cleanly at 390x844',
    (WidgetTester tester) async {
      await setMobileViewport(tester);

      final state = AppState(sessionStorage: MemorySessionStorage());
      addTearDown(state.dispose);

      await tester.pumpWidget(
        TitikLaparApp(initialState: state, restoreOnInit: false),
      );
      await tester.pumpAndSettle();

      // 1. Onboarding screen
      expect(
        find.text('Selamatkan makanan sebelum terlupakan.'),
        findsOneWidget,
      );
      expect(find.text('Mulai Sekarang'), findsOneWidget);
      expect(find.text('Masuk'), findsOneWidget);

      // Open ServerSettingsSheet from Onboarding header mode pill
      await tester.tap(find.text('Mode: Demo Lokal'));
      await tester.pumpAndSettle();
      expect(find.text('Pengaturan Server & Mode'), findsOneWidget);
      expect(find.text('Mode Demo Lokal — Offline Parity'), findsOneWidget);
      expect(find.text('Server Backend Django DRF'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // Navigate to RegisterScreen & verify Email field
      await tester.tap(find.text('Mulai Sekarang'));
      await tester.pumpAndSettle();
      expect(find.text('Daftar ke TitikLapar'), findsOneWidget);
      expect(find.widgetWithText(TitikTextField, 'Email'), findsOneWidget);

      // Register a new account in Local Demo parity
      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(TitikTextField, 'Nama pengguna'),
          matching: find.byType(TextFormField),
        ),
        'budi_ui',
      );
      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(TitikTextField, 'Email'),
          matching: find.byType(TextFormField),
        ),
        'budi@ui.ac.id',
      );
      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(TitikTextField, 'Kata sandi'),
          matching: find.byType(TextFormField),
        ),
        'KuatUnik!273',
      );
      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(TitikTextField, 'Ulangi kata sandi'),
          matching: find.byType(TextFormField),
        ),
        'KuatUnik!273',
      );
      await tester.scrollUntilVisible(
        find.widgetWithText(FilledButton, 'Daftar'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Daftar'));
      await tester.pumpAndSettle();

      // Auto-logged in to Beranda
      expect(find.textContaining('Selamat Datang,'), findsOneWidget);
      expect(state.profile.username, 'budi_ui');
      expect(state.profile.email, 'budi@ui.ac.id');

      // Log out -> returns to RegisterScreen -> switch to LoginScreen
      await state.logout();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('Sudah punya akun'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.textContaining('Sudah punya akun'));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke TitikLapar'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(TitikTextField, 'Nama pengguna'),
          matching: find.byType(TextFormField),
        ),
        'nadia',
      );
      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(TitikTextField, 'Kata sandi'),
          matching: find.byType(TextFormField),
        ),
        'TitikLapar2026!',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Selamat Datang, Nadia Putri'), findsOneWidget);
      expect(find.text('Bayam segar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Beranda KPIs, Makananku, Food Detail Sheet, and Tambah Makanan (9 categories & photo URL)',
    (WidgetTester tester) async {
      await setMobileViewport(tester);
      final state = AppState(
        startAuthenticated: true,
        sessionStorage: MemorySessionStorage(),
      );
      addTearDown(state.dispose);

      await tester.pumpWidget(
        TitikLaparApp(initialState: state, skipOnboarding: true),
      );
      await tester.pumpAndSettle();

      // Beranda shows KPIs aligned with TitikLapar/views.py
      expect(find.text('Makanan tersimpan'), findsOneWidget);
      expect(find.text('Perlu diperhatikan'), findsOneWidget);
      expect(find.text('Sedang dibagikan'), findsOneWidget);

      // Switch to Makananku tab
      await tester.tap(find.text('Makananku'));
      await tester.pumpAndSettle();

      final makanankuScrollable = find
          .descendant(
            of: find.byType(MakanankuScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      await tester.scrollUntilVisible(
        find.text('Bayam segar'),
        200,
        scrollable: makanankuScrollable,
      );
      expect(find.text('Bayam segar'), findsOneWidget);

      // Open Food Detail Modal Sheet
      await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Detail').first);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Detail').first);
      await tester.pumpAndSettle();
      expect(find.text('Hapus Makanan'), findsOneWidget);

      // Dismiss Food Detail Sheet
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      // Open Tambah Makanan via shell FAB
      await tester.tap(find.byKey(const Key('main-shell-fab-add-food')));
      await tester.pumpAndSettle();
      expect(find.text('Tambah Makanan'), findsOneWidget);

      // Verify all 9 Django categories exist in the category selector
      for (final category in FoodCategory.values) {
        expect(find.text(category.label), findsOneWidget);
      }

      // Fill name, enter Google Drive URL, submit
      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(TitikTextField, 'Nama makanan'),
          matching: find.byType(TextFormField),
        ),
        'Tempe bacem',
      );
      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(TitikTextField, 'URL Foto (opsional)'),
          matching: find.byType(TextFormField),
        ),
        'https://drive.google.com/file/d/1DemoDriveId/view',
      );

      final addFoodSubmit = find.widgetWithText(FilledButton, 'Tambah makanan');
      await tester.scrollUntilVisible(
        addFoodSubmit,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(addFoodSubmit);
      await tester.pumpAndSettle();
      await tester.tap(addFoodSubmit);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Tempe bacem'),
        200,
        scrollable: makanankuScrollable,
      );
      expect(find.text('Tempe bacem'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Sharing, 6-per-page pagination, Buat Penawaran 10-char validation, Detail + DonorContact, and Peta clustering',
    (WidgetTester tester) async {
      await setMobileViewport(tester);
      final state = AppState(
        startAuthenticated: true,
        sessionStorage: MemorySessionStorage(),
      );
      addTearDown(state.dispose);

      await tester.pumpWidget(
        TitikLaparApp(initialState: state, skipOnboarding: true),
      );
      await tester.pumpAndSettle();

      // Switch to Berbagi tab
      await tester.tap(find.text('Berbagi'));
      await tester.pumpAndSettle();
      expect(find.text('Papan Berbagi'), findsOneWidget);

      final sharingScrollable = find
          .descendant(
            of: find.byType(PapanBerbagiScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      // 7 active demo offers -> 6 visible initially + 'Lihat lebih banyak penawaran'
      await tester.scrollUntilVisible(
        find.text('Lihat lebih banyak penawaran'),
        250,
        scrollable: sharingScrollable,
      );
      await tester.pumpAndSettle();
      final loadMoreFinder = find.text('Lihat lebih banyak penawaran');
      expect(loadMoreFinder, findsOneWidget);
      // Tap on the left side of the full-width button to stay clear of the bottom-right FAB
      await tester.tapAt(
        tester.getTopLeft(loadMoreFinder) + const Offset(24, 10),
      );
      await tester.pumpAndSettle();

      // After loading page 2, all 7 are visible and load-more disappears
      expect(find.text('Lihat lebih banyak penawaran'), findsNothing);

      // Open Buat Penawaran via FAB & test 10-char description validation
      await tester.tap(find.byKey(const Key('main-shell-fab-create-offer')));
      await tester.pumpAndSettle();
      expect(find.text('Buat Penawaran'), findsWidgets);

      // Select a shareable food from the dropdown
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Bayam segar').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(TitikTextField, 'Petunjuk pengambilan'),
          matching: find.byType(TextFormField),
        ),
        'singkat',
      );
      await tester.scrollUntilVisible(
        find.text('Publikasikan Penawaran'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Publikasikan Penawaran'));
      await tester.pumpAndSettle();
      expect(
        find.text('Petunjuk pengambilan minimal 10 karakter.'),
        findsOneWidget,
      );

      // Enter valid >= 10 char description and submit
      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(TitikTextField, 'Petunjuk pengambilan'),
          matching: find.byType(TextFormField),
        ),
        'Ambil di depan gerbang kos Kukusan sebelum magrib.',
      );
      await tester.ensureVisible(find.text('Publikasikan Penawaran'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publikasikan Penawaran'));
      await tester.pumpAndSettle();

      // Open community offer detail ('Roti gandum utuh') and open DonorContactModalSheet
      await tester.scrollUntilVisible(
        find.text('Roti gandum utuh'),
        -250,
        scrollable: sharingScrollable,
      );
      await tester.drag(sharingScrollable, const Offset(0, 220));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Roti gandum utuh'));
      await tester.pumpAndSettle();

      expect(find.text('Hubungi Donor'), findsOneWidget);
      await tester.tap(find.text('Hubungi Donor'));
      await tester.pumpAndSettle();
      expect(find.textContaining('rani_p'), findsWidgets);
      expect(find.textContaining('6281322004110'), findsWidgets);

      // Close DonorContactModalSheet
      await tester.tap(find.widgetWithText(FilledButton, 'Tutup'));
      await tester.pumpAndSettle();

      // Clear any active SnackBar, scroll Lihat lokasi clear of bottom bar, and tap it
      ScaffoldMessenger.of(
        tester.element(find.text('Lihat lokasi')),
      ).clearSnackBars();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Lihat lokasi'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lihat lokasi'));
      await tester.pumpAndSettle();

      expect(state.selectedTabIndex, 3);
      expect(find.text('Pin menunjukkan area umum'), findsOneWidget);
      expect(state.clusteredMapPins.any((c) => c.count >= 2), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Lokasi Tersimpan (Nominatim + LOCATION_IN_USE), Notifikasi, Profil, Edit Profil, and Hapus Akun',
    (WidgetTester tester) async {
      await setMobileViewport(tester);
      final state = AppState(
        startAuthenticated: true,
        sessionStorage: MemorySessionStorage(),
      );
      addTearDown(state.dispose);

      await tester.pumpWidget(
        TitikLaparApp(initialState: state, skipOnboarding: true),
      );
      await tester.pumpAndSettle();

      // 1. Open Notifikasi from Home bell icon
      await tester.tap(find.byIcon(Icons.notifications_none_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Notifikasi'), findsOneWidget);
      expect(find.text('Perbarui Pengingat'), findsOneWidget);

      final notifScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Tandai sudah dibaca').first,
        150,
        scrollable: notifScrollable,
      );
      await tester.drag(notifScrollable, const Offset(0, -120));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tandai sudah dibaca').first);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Tandai semua dibaca'),
        -150,
        scrollable: notifScrollable,
      );
      await tester.tap(find.text('Tandai semua dibaca'));
      await tester.pumpAndSettle();
      expect(state.unreadNotificationCount, 0);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // 2. Open Lokasi Tersimpan from Home location pill
      await tester.tap(find.text('Rumah — Beji').first);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(LokasiTersimpanScreen),
          matching: find.text('Lokasi Tersimpan'),
        ),
        findsWidgets,
      );
      await tester.scrollUntilVisible(
        find.text('Dipakai di penawaran'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(LokasiTersimpanScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Dipakai di penawaran'), findsWidgets);
      await tester.scrollUntilVisible(
        find.widgetWithText(FilledButton, 'Tambah'),
        -200,
        scrollable: find
            .descendant(
              of: find.byType(LokasiTersimpanScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );

      // Open Tambah Lokasi sheet and test offline Nominatim search
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Tambah'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Tambah'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Contoh: Kukusan, Beji, Margonda'),
        'Margonda',
      );
      await tester.tap(find.text('Cari Area'));
      await tester.pumpAndSettle();
      expect(find.text('Margonda'), findsWidgets);

      // Close sheet and navigate back to Beranda
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 3. Open Profil from avatar ('NP' for Nadia Putri)
      await tester.tap(find.text('NP'));
      await tester.pumpAndSettle();
      expect(find.text('Nadia Putri'), findsWidgets);

      // Scroll to Edit Profil and open it
      await tester.scrollUntilVisible(
        find.text('Edit Profil'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Edit Profil'), findsOneWidget);
      await tester.tap(find.text('Edit Profil'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(TitikTextField, 'ID Line'),
          matching: find.byType(TextFormField),
        ),
        'nadia_updated',
      );
      await tester.scrollUntilVisible(
        find.text('Simpan perubahan'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Simpan perubahan'));
      await tester.pumpAndSettle();
      expect(state.profile.lineId, 'nadia_updated');

      // 4. Open Hapus Akun modal & delete account with password + confirmation
      await tester.scrollUntilVisible(
        find.text('Hapus Akun'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Hapus Akun'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Akun Permanen'), findsWidgets);

      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(TitikTextField, 'Kata sandi saat ini'),
          matching: find.byType(TextFormField),
        ),
        'TitikLapar2026!',
      );
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus Akun Permanen'));
      await tester.pumpAndSettle();

      // Returned to LoginScreen after deletion
      expect(state.isAuthenticated, isFalse);
      expect(find.text('Masuk ke TitikLapar'), findsOneWidget);
      expect(state.apiConfig.mode, ApiMode.localDemo);
      expect(tester.takeException(), isNull);
    },
  );
}
