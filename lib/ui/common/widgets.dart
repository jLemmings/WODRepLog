import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme.dart';

/// The plain chalk ground behind every screen.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: Chalk.ground, child: child);
  }
}

/// A white "paper" card for grouped content.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    // A Material (not a DecoratedBox) so ListTiles and ink splashes inside
    // the panel paint on it.
    return Material(
      color: Chalk.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(4)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding ?? const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}

/// Small uppercase label above a group, with an optional trailing action.
class PanelTitle extends StatelessWidget {
  const PanelTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(text.toUpperCase(), style: Chalk.label)),
        ?trailing,
      ],
    );
  }
}

/// The big condensed headline at the top of a tab.
class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(title.toUpperCase(), style: Chalk.headline(44)),
            ),
            ?trailing,
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(subtitle!, style: Chalk.caption.copyWith(fontSize: 15)),
        ],
      ],
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel({super.key, required this.text, this.caption});

  final String text;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text.toUpperCase(), style: Chalk.label),
        if (caption != null) ...[
          const SizedBox(height: 4),
          Text(caption!, style: Chalk.caption),
        ],
      ],
    );
  }
}

/// A thick ink rule that opens a list, as in a printed log.
class InkRule extends StatelessWidget {
  const InkRule({super.key});

  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: 2, child: ColoredBox(color: Chalk.ink));
}

/// A tappable row separated by a hairline, the main list element.
class LogRow extends StatelessWidget {
  const LogRow({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.minHeight = 72,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Chalk.line)),
          ),
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.centerLeft,
          child: child,
        ),
      ),
    );
  }
}

/// A small uppercase tag, e.g. "BEST".
class AccentTag extends StatelessWidget {
  const AccentTag(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontFamily: Chalk.body,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1,
        color: Chalk.accentText,
      ),
    );
  }
}

/// A round outlined icon button, used in headers.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    // Centered so an app bar slot cannot stretch it into an oval.
    return Center(
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        style: IconButton.styleFrom(
          fixedSize: const Size(44, 44),
          minimumSize: const Size(44, 44),
          maximumSize: const Size(44, 44),
          shape: const CircleBorder(),
          side: const BorderSide(color: Chalk.line),
          foregroundColor: Chalk.ink,
        ),
      ),
    );
  }
}

InputDecoration appInputDecoration({
  String? hint,
  String? label,
  Widget? suffix,
}) {
  return InputDecoration(hintText: hint, labelText: label, suffixIcon: suffix);
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Chalk.muted, size: 40),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Chalk.caption.copyWith(fontSize: 16),
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

Future<bool> confirmDelete(BuildContext context, String message) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message, style: const TextStyle(fontSize: 16)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: Chalk.accentText),
          child: Text(l10n.delete),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

String formatDate(BuildContext context, DateTime date) {
  return MaterialLocalizations.of(context).formatMediumDate(date);
}
