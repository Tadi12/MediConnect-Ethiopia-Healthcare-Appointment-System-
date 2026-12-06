// ignore_for_file: avoid_print, curly_braces_in_flow_control_structures
// tool/design_scan.dart — usage: dart run tool/design_scan.dart [files...]
import 'dart:io';

final String src = Platform.environment['SRC'] ?? 'lib';
final String designDir = Platform.environment['DESIGN_DIR'] ?? 'lib/design';
final bool scanAll = Platform.environment['SCAN_ALL'] == '1';

String norm(String p) =>
    p.replaceAll('\\', '/').replaceFirst(RegExp(r'^\./'), '');
bool isUi(String p) {
  final n = norm(p);
  return n.endsWith('.dart') &&
      !RegExp(r'\.(g|freezed|gr|mocks|config)\.dart$').hasMatch(n) &&
      !n.contains('/generated/') &&
      !n.startsWith('test/') &&
      !n.startsWith('tool/');
}

bool isToken(String p) => norm(p).startsWith('$designDir/');

class Check {
  Check(this.name, this.test, {this.review = false, this.inTokens = false});
  final String name;
  final bool Function(String line) test;
  final bool review;
  final bool inTokens;
}

Check rx(String name, String pattern,
    {bool review = false,
    bool inTokens = false,
    bool ci = false,
    bool unicode = false}) {
  final r = RegExp(pattern, caseSensitive: !ci, unicode: unicode);
  return Check(name, r.hasMatch, review: review, inTokens: inTokens);
}

bool _off(double n) => n > 2 && n % 4 != 0;
final _edge = RegExp(
    r'EdgeInsets(?:Directional)?\.(?:all|symmetric|only|fromLTRB|fromSTEB)\(([^)]*)\)');
final _gap =
    RegExp(r'SizedBox\(\s*(?:height|width)\s*:\s*(\d+(?:\.\d+)?)\s*[,)]');
final _num = RegExp(r'(?<![\w.])(\d+(?:\.\d+)?)(?![\w.])');
bool offGrid(String l) {
  for (final m in _edge.allMatches(l)) {
    for (final n in _num.allMatches(m.group(1)!)) {
      if (_off(double.parse(n.group(1)!))) return true;
    }
  }
  for (final m in _gap.allMatches(l)) {
    if (_off(double.parse(m.group(1)!))) return true;
  }
  return false;
}

final checks = <Check>[
  rx('colors',
      r'Color\(\s*0x|Color\.from(?:ARGB|RGBO)\(|\bColors\.(?!transparent\b)[a-z]\w*|\bCupertinoColors\.'),
  rx('seed',
      r'ColorScheme\.(?:fromSeed|fromSwatch|fromImageProvider|light|dark)\(|\bcolorSchemeSeed\s*:|\bprimarySwatch\s*:',
      inTokens: true),
  rx('alpha',
      r'\.withOpacity\(|\.withValues\(\s*alpha|\.withAlpha\(|Color\.alphaBlend\('),
  rx('glow',
      r'\bBoxShadow\(|\bShadow\(|\bshadows\s*:|\bblurRadius\s*:|\bspreadRadius\s*:|\bshadowColor\s*:'),
  rx('gradients',
      r'\b(?:Linear|Radial|Sweep)Gradient\(|\bShaderMask\(|\bgradient\s*:|ImageFilter\.blur|MaskFilter\.blur',
      inTokens: true),
  rx('badges', r'\b(?:Chip|RawChip|Badge)\(|\bBadge\.count\('),
  rx('badge-copy',
      r"""['"](?:NEW|BETA|PRO|HOT|POPULAR|MOST POPULAR|COMING SOON|AI[- ]POWERED|FEATURED)['"]"""),
  rx('heavy-type', r'FontWeight\.(?:w[7-9]00|bold)\b', inTokens: true),
  rx('raw-type', r'\bfontSize\s*:|\bTextStyle\(|\bGoogleFonts\.'),
  rx('tracking', r'letterSpacing\s*:\s*(?:[1-9]|0?\.[5-9])'),
  rx('no-scaling',
      r'TextScaler\.noScaling|textScaleFactor\s*:\s*1(?:\.0)?\b|\.clamp\(\s*maxScaleFactor\s*:\s*1(?:\.[0-9])?\s*[,)]',
      inTokens: true),
  rx('side-stripe', r'\b(?:left|right|start|end)\s*:\s*BorderSide\('),
  rx('raw-radius',
      r'Radius\.circular\(\s*\d|BorderRadius\.circular\(\s*\d|Radius\.elliptical\('),
  rx('elevation', r'\belevation\s*:\s*(?:[3-9]|\d{2,})', inTokens: true),
  rx('motion', r'Curves\.(?:bounce\w*|elastic\w*|\w*Back)\b|\b[Ss]himmer\w*',
      inTokens: true),
  rx('fake-copy',
      r'\b(?:lorem|ipsum|john doe|jane doe|acme|trusted by|seamless(?:ly)?|game-changing|cutting-edge|next-gen|empower|revolutioni[sz]e|supercharge|unlock the power|ai-powered)\b',
      ci: true,
      inTokens: true),
  rx('emoji', r'(?![©®™])\p{Extended_Pictographic}',
      unicode: true, inTokens: true),
  Check('off-grid', offGrid),
  rx('shapes', r'BoxShape\.circle|\bStadiumBorder\(|\bCircleBorder\(|\bCircleAvatar\(',
      review: true),
  rx('chips', r'\b(?:Filter|Choice|Input|Action)Chip\(', review: true),
  rx('glass', r'\bBackdropFilter\(', review: true),
  rx('opacity', r'\bOpacity\(', review: true),
  rx('mq-size',
      r'MediaQuery\.(?:of\(context\)\.size|sizeOf\()|\.width\s*\*\s*0?\.\d',
      review: true),
  rx('fixed-height', r'\b(?:Container|SizedBox)\(\s*height\s*:\s*\d{2,}',
      review: true),
  rx('slow-motion',
      r'Duration\(\s*(?:milliseconds\s*:\s*(?:[5-9]\d\d|\d{4,})|seconds\s*:)',
      review: true),
  rx('uppercase', r'\.toUpperCase\(\)', review: true),
  rx('elevated', r'\bElevatedButton\b', review: true),
  rx('copy-tells',
      r"""['"][^'"\n]*\w!['"]|\b(?:welcome back|oops|whoops|uh[- ]oh|congrat\w*|awesome|great job|well done|you got it)\b|['"](?:Incorrect|Wrong|Error|Failed|Invalid)\b""",
      review: true,
      ci: true),
];

const iconFamilies = <String, String>{
  'material': r'\bIcons\.',
  'cupertino': r'\bCupertinoIcons\.',
  'fontawesome': r'\bFontAwesomeIcons\.|\bFaIcon\(',
  'lucide': r'\bLucideIcons\.',
  'phosphor': r'\bPhosphorIcons\w*\.',
  'iconsax': r'\bIconsax\.',
  'hugeicons': r'\bHugeIcons\.',
};

List<String> gitChanged() {
  try {
    final a = Process.runSync('git', ['diff', '--name-only', 'HEAD'],
        runInShell: Platform.isWindows);
    final b = Process.runSync(
        'git', ['ls-files', '--others', '--exclude-standard'],
        runInShell: Platform.isWindows);
    if (a.exitCode != 0) return [];
    return {...'${a.stdout}\n${b.stdout}'.split(RegExp(r'\r?\n'))}
        .map(norm)
        .where((f) =>
            f.isNotEmpty &&
            f.startsWith('$src/') &&
            isUi(f) &&
            File(f).existsSync())
        .toList();
  } catch (_) {
    return [];
  }
}

List<String> walk(String dir) {
  final d = Directory(dir);
  if (!d.existsSync()) return [];
  return d
      .listSync(recursive: true)
      .whereType<File>()
      .map((f) => norm(f.path))
      .where(isUi)
      .toList();
}

void main(List<String> args) {
  var files = args.map(norm).where((f) => File(f).existsSync()).toList();
  var scope = 'explicit';
  if (files.isEmpty && !scanAll) {
    files = gitChanged();
    scope = 'git changed';
  }
  if (files.isEmpty) {
    files = walk(src);
    scope = 'all of $src';
  }
  if (files.isEmpty) {
    print('SCAN: 0 Dart UI files found');
    exit(0);
  }

  final hits = {for (final c in checks) c.name: <String>[]};
  hits['sheet-safe'] = [];
  hits['pinned-bottom'] = [];
  final families = <String, String>{};

  for (final f in files) {
    final lines = File(f).readAsLinesSync();
    final tok = isToken(f);
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final t = line.trimLeft();
      if (t.startsWith('//') ||
          t.startsWith('*') ||
          t.startsWith('/*') ||
          t.startsWith('import ')) continue;
      final where =
          '$f:${i + 1} | ${line.trim().length > 110 ? line.trim().substring(0, 110) : line.trim()}';
      for (final c in checks) {
        if (tok && !c.inTokens) continue;
        if (c.test(line)) hits[c.name]!.add(where);
      }
      if (!tok) {
        if (RegExp(r'\bshow(?:Modal)?BottomSheet\s*(?:<[^>]*>)?\(')
            .hasMatch(line)) {
          final block = lines
              .sublist(i, i + 25 < lines.length ? i + 25 : lines.length)
              .join('\n');
          if (!RegExp(r'useSafeArea\s*:\s*true').hasMatch(block)) {
            hits['sheet-safe']!.add(where);
          }
        }
        if (RegExp(r'\bPositioned\(').hasMatch(line)) {
          final block = lines
              .sublist(i, i + 6 < lines.length ? i + 6 : lines.length)
              .join('\n');
          if (RegExp(r'\bbottom\s*:\s*\d').hasMatch(block) &&
              !block.contains('viewPadding')) {
            hits['pinned-bottom']!.add(where);
          }
        }
        iconFamilies.forEach((name, p) {
          if (RegExp(p).hasMatch(line)) families.putIfAbsent(name, () => where);
        });
      }
    }
  }
  hits['icon-families'] = families.length > 1
      ? families.entries.map((e) => '${e.key}: ${e.value}').toList()
      : <String>[];

  const hardExtra = ['sheet-safe', 'icon-families'];
  const reviewExtra = ['pinned-bottom'];
  final hardNames = [
    ...checks.where((c) => !c.review).map((c) => c.name),
    ...hardExtra
  ];
  final reviewNames = [
    ...checks.where((c) => c.review).map((c) => c.name),
    ...reviewExtra
  ];

  var hardFails = 0;
  for (final n in [...hardNames, ...reviewNames]) {
    final h = hits[n]!;
    final review = reviewNames.contains(n);
    if (!review) hardFails += h.length;
    if (h.isEmpty) continue;
    print('\n[${review ? 'REVIEW' : 'FAIL'}] $n (${h.length})');
    for (final x in h.take(8)) {
      print('  $x');
    }
  }
  String counts(List<String> names) =>
      names.map((n) => '$n=${hits[n]!.length}').join(' ');
  print(
      '\nPROOF 1: scan on ${files.length} files ($scope): ${counts(hardNames)} | ${counts(reviewNames)}');
  exit(hardFails > 0 ? 1 : 0);
}
