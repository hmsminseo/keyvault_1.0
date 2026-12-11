import 'package:keyvault/app_name.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/biometric_store.dart';
import 'package:keyvault/src/screens.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:material_ui/material_ui.dart';

class KeyvaultApp extends StatefulWidget {
  const KeyvaultApp({
    super.key,
    required this.core,
    required this.settings,
    required this.biometrics,
    required this.vaultPath,
    this.screenshot,
    this.lightOnly = false,
    this.trackIdle = true,
    this.textScale = 1,
    this.forcedDirection,
  });

  final VaultCore core;
  final SettingsStore settings;
  final BiometricStore biometrics;
  final String vaultPath;
  final String? screenshot;
  final bool lightOnly;
  final bool trackIdle;
  final double textScale;
  final TextDirection? forcedDirection;

  @override
  State<KeyvaultApp> createState() => _KeyvaultAppState();
}

class _KeyvaultAppState extends State<KeyvaultApp> with WidgetsBindingObserver {
  late final VaultController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = VaultController(
      core: widget.core,
      settings: widget.settings,
      biometrics: widget.biometrics,
      vaultPath: widget.vaultPath,
      trackIdle: widget.trackIdle,
    );
    _controller.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
    _controller.start(screenshot: widget.screenshot);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final background =
        state == AppLifecycleState.paused || state == AppLifecycleState.hidden;
    if (background && _controller.autoLock && !_controller.suppressLock) {
      _controller.lock();
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = _controller.settings.languageCode;
    return Listener(
      onPointerDown: (_) => _controller.bumpActivity(),
      child: MaterialApp(
        title: kAppName,
        debugShowCheckedModeBanner: false,
        theme: keyvaultTheme(Brightness.light),
        darkTheme: keyvaultTheme(Brightness.dark),
        themeMode: widget.lightOnly ? ThemeMode.light : ThemeMode.system,
        locale: language == null ? null : Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(textScaler: TextScaler.linear(widget.textScale)),
            child: Directionality(
              textDirection: widget.forcedDirection ?? Directionality.of(context),
              child: child ?? const SizedBox.shrink(),
            ),
          );
        },
        home: _Home(controller: _controller),
      ),
    );
  }
}

class _Home extends StatelessWidget {
  const _Home({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (controller.phase) {
      VaultPhase.loading => Scaffold(
        body: Center(child: Text(l10n.working)),
      ),
      VaultPhase.create => CreateVaultScreen(controller: controller),
      VaultPhase.unlock => UnlockScreen(controller: controller),
      VaultPhase.ready => _VaultShell(controller: controller),
    };
  }
}

class _VaultShell extends StatelessWidget {
  const _VaultShell({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final showingLogin = controller.openLoginId != null || controller.editing;
    final body = PageFrame(child: _body(l10n));
    final destinations = [
      NavigationDestination(icon: const Icon(Icons.key), label: l10n.logins),
      NavigationDestination(icon: const Icon(Icons.password), label: l10n.generator),
      NavigationDestination(icon: const Icon(Icons.settings), label: l10n.settings),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(showingLogin ? _title(l10n) : kAppName),
        leading: showingLogin
            ? IconButton(
                tooltip: l10n.back,
                onPressed: controller.closeLogin,
                icon: const Icon(Icons.arrow_back),
              )
            : null,
      ),
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: controller.tab.index,
                  onDestinationSelected: (index) =>
                      controller.showTab(VaultTab.values[index]),
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final destination in destinations)
                      NavigationRailDestination(
                        icon: destination.icon,
                        label: Text(destination.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
      floatingActionButton: controller.tab == VaultTab.logins && !showingLogin
          ? FloatingActionButton.extended(
              onPressed: () => controller.beginEdit(),
              icon: const Icon(Icons.add),
              label: Text(l10n.addLogin),
            )
          : null,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: controller.tab.index,
              onDestinationSelected: (index) => controller.showTab(VaultTab.values[index]),
              destinations: destinations,
            ),
    );
  }

  String _title(AppLocalizations l10n) {
    if (controller.editing) {
      return controller.openLoginId == null ? l10n.addLogin : l10n.editLogin;
    }
    return l10n.loginDetails;
  }

  Widget _body(AppLocalizations l10n) {
    if (controller.editing) {
      return LoginEditScreen(controller: controller);
    }
    if (controller.openLoginId != null) {
      return LoginDetailScreen(controller: controller);
    }
    return switch (controller.tab) {
      VaultTab.logins => LoginListScreen(controller: controller),
      VaultTab.generator => GeneratorScreen(controller: controller),
      VaultTab.settings => SettingsScreen(controller: controller),
    };
  }
}
