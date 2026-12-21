import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

abstract final class Imoved {
  static const paper = Color(0xFF09090B);
  static const elevated = Color(0xFF161618);
  static const ink = Color(0xFFF3F0EA);
  static const muted = Color(0xFF9A948C);
  static const line = Color(0xFF2C2C31);
  static const warn = Color(0xFFE7A394);
  static const recorded = Color(0xFFC6A36A);
  static const hover = Color(0xFF1E1E22);
  static const white = elevated;

  /// Microsoft / Material minimum for a finger or stylus.
  static const minTap = 48.0;

  /// Below this width the move list becomes a drawer (tablets, 2-in-1s).
  static const compactBreakpoint = 960.0;

  /// Mac App Store chrome (Things / Craft / 1Password split-view), not Windows.
  static bool get macShell =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  /// iPadOS store binary (TARGETED_DEVICE_FAMILY = 2).
  static bool get ipadShell =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Android phones and tablets. Wide windows keep the tablet rail.
  static bool get androidShell =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// SF Pro + Apple-leaning chrome on Mac and iPad.
  static bool get appleShell => macShell || ipadShell;

  /// iPad and Android tablets share the wider split-view measure.
  static bool get tabletShell => ipadShell || androidShell;

  /// Room for the traffic lights when the titlebar overlays the sidebar.
  static const macTitlebarInset = 36.0;

  /// iPad landscape is ~1366×1024 pt (12.9″ @2x). Sidebar a touch wider
  /// than phone-density Windows chrome — closer to Things / Craft on iPad.
  /// Android tablets use the same rail; phones stay on the compact drawer.
  static double get sidebarWidth =>
      tabletShell ? 268.0 : (macShell ? 248.0 : 236.0);

  static double get railRowMin => macShell ? 32.0 : minTap;

  /// Walkthrough inspector width (Notion / Things secondary column).
  static double get guideWidth => tabletShell ? 400.0 : 360.0;

  /// Start / mailbox two-column once the content pane is this wide.
  static const splitContent = 720.0;

  /// Keep form columns readable on a wide iPad or Android tablet pane.
  static double get readableColumn => tabletShell ? 560.0 : 640.0;

  static BoxConstraints pane({required double windows, double mac = 680}) {
    if (tabletShell) return BoxConstraints(maxWidth: readableColumn);
    return BoxConstraints(maxWidth: macShell ? mac : windows);
  }

  static const displayFamily = 'Georgia';
  static const displayFallback = <String>[
    'Iowan Old Style',
    'Palatino Linotype',
    'Times New Roman',
  ];

  /// Logo-only Georgia face. Headings use [title] (sans).
  static TextStyle display({
    double size = 40,
    FontStyle style = FontStyle.normal,
    Color color = ink,
    double height = 1,
  }) {
    return TextStyle(
      fontFamily: displayFamily,
      fontFamilyFallback: displayFallback,
      fontSize: size,
      height: height,
      fontStyle: style,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.6,
      color: color,
    );
  }

  static const uiFamily = 'Segoe UI';
  static const uiFallback = <String>[
    'SF Pro Text',
    'Helvetica Neue',
    'Arial',
  ];

  /// Same Georgia + dark palette as Windows; SF Pro on Mac and iPad.
  static String get uiFamilyForPlatform =>
      appleShell ? 'SF Pro Text' : uiFamily;

  /// iPad HIG leans larger than dense desktop (body ~17pt; Things/Craft feel).
  static double get typeScale => ipadShell ? 1.18 : 1.0;

  static const title = TextStyle(
    fontFamily: uiFamily,
    fontFamilyFallback: uiFallback,
    fontSize: 32,
    height: 1.18,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
    color: ink,
  );

  static const body = TextStyle(
    fontFamily: uiFamily,
    fontFamilyFallback: uiFallback,
    fontSize: 15,
    height: 1.5,
    color: ink,
  );
  static const quiet = TextStyle(
    fontFamily: uiFamily,
    fontFamilyFallback: uiFallback,
    fontSize: 14,
    height: 1.5,
    color: muted,
  );
  static const label = TextStyle(
    fontFamily: uiFamily,
    fontFamilyFallback: uiFallback,
    fontSize: 12,
    height: 1.35,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.2,
    color: muted,
  );

  static ThemeData theme() {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: line),
    );
    final focused = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: ink, width: 1.4),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      visualDensity: macShell
          ? VisualDensity.compact
          : (ipadShell
              ? const VisualDensity(horizontal: 0, vertical: 0.5)
              : VisualDensity.standard),
      materialTapTargetSize: macShell
          ? MaterialTapTargetSize.shrinkWrap
          : MaterialTapTargetSize.padded,
      fontFamily: uiFamilyForPlatform,
      scaffoldBackgroundColor: paper,
      // No ink ripple (desktop), but a filled highlight so a finger sees the press.
      splashFactory: NoSplash.splashFactory,
      highlightColor: hover,
      splashColor: Colors.transparent,
      colorScheme: const ColorScheme.dark(
        primary: ink,
        onPrimary: paper,
        surface: paper,
        onSurface: ink,
        error: warn,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: ink,
        selectionColor: Color(0x33F3F0EA),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: elevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: elevated,
        contentPadding: EdgeInsetsDirectional.symmetric(
          horizontal: 16,
          vertical: ipadShell ? 18 : 16,
        ),
        hintStyle: TextStyle(
          color: const Color(0xFF6E6A64),
          fontSize: ipadShell ? 17 : 16,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: focused,
        errorBorder: border.copyWith(
          borderSide: const BorderSide(color: warn),
        ),
        focusedErrorBorder: focused.copyWith(
          borderSide: const BorderSide(color: warn, width: 1.4),
        ),
        errorStyle: const TextStyle(color: warn, fontSize: 13),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          backgroundColor: ink,
          foregroundColor: paper,
          disabledBackgroundColor: line,
          disabledForegroundColor: muted,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: uiFamily,
            fontFamilyFallback: uiFallback,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: muted,
          minimumSize: const Size(minTap, minTap),
          tapTargetSize: MaterialTapTargetSize.padded,
          textStyle: TextStyle(
            fontFamily: uiFamilyForPlatform,
            fontFamilyFallback: uiFallback,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size(double.infinity, minTap),
          side: const BorderSide(color: line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: uiFamily,
            fontFamilyFallback: uiFallback,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: elevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: line),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: muted,
          minimumSize: const Size(minTap, minTap),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: hover,
        disabledColor: line,
        selectedColor: recorded,
        secondarySelectedColor: recorded,
        padding: EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 8),
        labelStyle: TextStyle(
          fontFamily: uiFamily,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: ink,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: uiFamily,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: paper,
        ),
        side: BorderSide(color: line),
        shape: StadiumBorder(),
      ),
      dividerTheme: const DividerThemeData(
        color: line,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: muted,
        textColor: ink,
        tileColor: Colors.transparent,
        selectedTileColor: hover,
        contentPadding: EdgeInsetsDirectional.symmetric(horizontal: 16),
        minVerticalPadding: 12,
        minTileHeight: minTap,
      ),
      tabBarTheme: const TabBarThemeData(
        overlayColor: WidgetStateProperty.fromMap({
          WidgetState.pressed: hover,
          WidgetState.hovered: hover,
        }),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        showDuration: const Duration(seconds: 3),
        triggerMode: TooltipTriggerMode.longPress,
        decoration: BoxDecoration(
          color: elevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: line),
        ),
        textStyle: const TextStyle(
          fontFamily: uiFamily,
          fontSize: 12,
          color: ink,
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.all(10),
        radius: const Radius.circular(8),
        thumbVisibility: WidgetStateProperty.all(true),
        trackVisibility: WidgetStateProperty.all(false),
        interactive: true,
        thumbColor: WidgetStateProperty.all(muted.withValues(alpha: 0.55)),
      ),
    );
  }
}

/// Finger, stylus, and trackpad can drag-scroll. Mouse stays a pointer so
/// [SelectionArea] text selection is not stolen by a drag-to-scroll gesture.
class ImovedScrollBehavior extends MaterialScrollBehavior {
  const ImovedScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.unknown,
      };
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    final style = Imoved.display(size: size, height: 0.98);
    return Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: "I've\n"),
          TextSpan(
            text: 'Moved',
            style: style.copyWith(fontStyle: FontStyle.italic),
          ),
        ],
      ),
      style: style,
      textAlign: TextAlign.start,
    );
  }
}
