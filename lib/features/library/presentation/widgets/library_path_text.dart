import "package:material_ui/material_ui.dart";

import "../../../../app/presentation/ame_overlay_semantics.dart";

class LibraryPathText extends StatelessWidget {
  const LibraryPathText({
    required this.text,
    required this.path,
    this.alwaysShowPathTooltip = false,
    this.textKey,
    super.key,
  });

  final String text;
  final String path;
  final bool alwaysShowPathTooltip;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final style = DefaultTextStyle.of(context).style;
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          maxLines: 1,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final truncated = painter.didExceedMaxLines;
        painter.dispose();
        final label = Text(
          text,
          key: textKey,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
        Widget content = label;
        if (alwaysShowPathTooltip || truncated) {
          final fullPath = displayLibraryPath(path);
          content = AmeTooltip(message: fullPath, child: label);
          if (fullPath == text) {
            content = Semantics(
              label: text,
              excludeSemantics: true,
              child: content,
            );
          }
        }
        return Align(alignment: Alignment.centerLeft, child: content);
      },
    );
  }
}

String displayLibraryPath(String path) {
  if (path.startsWith(r"\\?\UNC\")) {
    return r"\\" + path.substring(8);
  }
  if (RegExp(r"^\\\\\?\\[A-Za-z]:\\").hasMatch(path)) {
    return path.substring(4);
  }
  return path;
}

String displayLibraryFolderPath(String rootPath, String relativePath) {
  final root = rootPath.replaceFirst(RegExp(r"\\+$"), "");
  final relative = relativePath.replaceAll("/", "\\");
  return relative.isEmpty ? root : "$root\\$relative";
}

String displayLibraryFileName(String path) {
  final separatorIndex = path.lastIndexOf("\\");
  if (separatorIndex < 0 || separatorIndex == path.length - 1) {
    return path;
  }
  return path.substring(separatorIndex + 1);
}
