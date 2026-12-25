import 'dart:collection';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'dom_cleaner_script.dart';

/// UserScript bundle and storefront action triggers for Velina WebView.
class WebviewScripts {
  const WebviewScripts._();

  /// Main-frame-only document-start and document-end user scripts.
  static final UnmodifiableListView<UserScript> initialUserScripts =
      UnmodifiableListView<UserScript>([
        UserScript(
          source: DomCleanerScript.startScript,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          forMainFrameOnly: true,
        ),
        UserScript(
          source: DomCleanerScript.endScript,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
          forMainFrameOnly: true,
        ),
      ]);

  /// Invokes Salla's native categories drawer via `window.__velinaOpenCategories()`.
  static const String openCategoriesJs =
      '(function(){ try { return typeof window.__velinaOpenCategories === "function" ? window.__velinaOpenCategories() : false; } catch(e){ return false; } })();';

  /// Dismisses Salla's mobile drawer via `window.__velinaCloseDrawer()`.
  static const String closeDrawerJs =
      '(function(){ try { return typeof window.__velinaCloseDrawer === "function" ? window.__velinaCloseDrawer() : false; } catch(e){ return false; } })();';

  /// Opens Salla's native account menu or login modal via
  /// `window.__velinaOpenAccount()`. Returns `true` when handled in-page.
  static const String openAccountJs =
      '(function(){ try { return typeof window.__velinaOpenAccount === "function" ? window.__velinaOpenAccount() : false; } catch(e){ return false; } })();';
}
