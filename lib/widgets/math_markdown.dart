import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import '../services/localization_service.dart';

/// Premium Glassmorphic Math Card Widget for LaTeX Formulas
class MathCardWidget extends StatefulWidget {
  final String mathCode;
  final bool isDark;

  const MathCardWidget({
    super.key,
    required this.mathCode,
    required this.isDark,
  });

  @override
  State<MathCardWidget> createState() => _MathCardWidgetState();
}

class _MathCardWidgetState extends State<MathCardWidget> {
  bool _isCopied = false;

  void _copyToClipboard() {
    HapticFeedback.lightImpact();
    Clipboard.setData(ClipboardData(text: widget.mathCode));
    setState(() {
      _isCopied = true;
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _isCopied = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final cardBg = isDark
        ? const Color(0xFF111827) // Slate 900
        : const Color(0xFFF8FAFC); // Slate 50
    final headerBg = isDark
        ? const Color(0xFF1E293B) // Slate 800
        : const Color(0xFFF1F5F9); // Slate 100
    final borderColor = isDark
        ? Colors.white.withOpacity(0.08)
        : Colors.black.withOpacity(0.06);
    final mathColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: isDark ? Colors.black.withOpacity(0.3) : Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                color: headerBg,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Badge & Icon
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.indigoAccent.withOpacity(0.2)
                                : Colors.indigo.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Icon(
                            Icons.functions_rounded,
                            size: 14,
                            color: isDark ? Colors.indigoAccent : Colors.indigo[700],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          LocalizationService.currentLanguage == 'tr' ? 'MATEMATİK / FORMÜL' : 'MATH / FORMULA',
                          style: TextStyle(
                            color: isDark ? Colors.white60 : Colors.black54,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                    // Copy LaTeX button
                    GestureDetector(
                      onTap: _copyToClipboard,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: _isCopied
                            ? Row(
                                key: const ValueKey('copied'),
                                children: [
                                  const Icon(Icons.check_rounded, color: Colors.green, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    LocalizationService.t('copied'),
                                    style: const TextStyle(
                                      color: Colors.green,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              )
                            : Row(
                                key: const ValueKey('copy'),
                                children: [
                                  Icon(
                                    Icons.copy_rounded,
                                    color: isDark ? Colors.white54 : Colors.black54,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'LaTeX',
                                    style: TextStyle(
                                      color: isDark ? Colors.white54 : Colors.black54,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              // Math expression body
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Center(
                    child: Math.tex(
                      widget.mathCode,
                      mathStyle: MathStyle.display,
                      textStyle: TextStyle(
                        color: mathColor,
                        fontSize: 18,
                      ),
                      onErrorFallback: (err) {
                        return SelectableText(
                          widget.mathCode,
                          style: TextStyle(
                            color: isDark ? Colors.orangeAccent : Colors.orange[800],
                            fontFamily: 'monospace',
                            fontSize: 14,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Helper function to pre-process text and sanitize common LLM LaTeX outputs
/// - Converts true display/block formulas ($$, \[, \begin{...}) into ```math ... ``` blocks
///   for dedicated KaTeX MathCardWidget rendering.
/// - Transforms inline LaTeX, fractions (\frac{a}{b}), roots (\sqrt{x}), superscripts,
///   subscripts, Greek letters, and symbols into clean, natural mathematical typography
///   (e.g., ½, ¾, (x+1)/(x-1), √(Δ), ±, Δ, x²) so options and running sentences never show raw backslashes or curly braces.
String preprocessMathText(String text) {
  if (text.isEmpty) return text;

  String processed = text;

  // 1. Preserve and convert true BLOCK / DISPLAY formulas into ```math\n...\n``` blocks
  // (a) $$ ... $$
  processed = processed.replaceAllMapped(
    RegExp(r'\$\$\s*([\s\S]*?)\s*\$\$'),
    (match) {
      final code = match[1]?.trim() ?? '';
      if (code.isEmpty) return '';
      return '\n\n```math\n$code\n```\n\n';
    },
  );

  // (b) \[ ... \]
  processed = processed.replaceAllMapped(
    RegExp(r'\\\[\s*([\s\S]*?)\s*\\\]'),
    (match) {
      final code = match[1]?.trim() ?? '';
      if (code.isEmpty) return '';
      return '\n\n```math\n$code\n```\n\n';
    },
  );

  // (c) \begin{...} ... \end{...} environments
  processed = processed.replaceAllMapped(
    RegExp(r'\\begin\{(equation|align|gather|matrix|pmatrix|bmatrix|vmatrix|cases)\*?\}([\s\S]*?)\\end\{\1\*?\}'),
    (match) {
      final env = match[1] ?? 'equation';
      final inner = match[2] ?? '';
      final code = '\\begin{$env}$inner\\end{$env}'.trim();
      return '\n\n```math\n$code\n```\n\n';
    },
  );

  // 2. Protect existing code blocks (```...```) so we only clean math in text parts
  final codeBlockRegex = RegExp(r'(```[\s\S]*?```)');
  final parts = processed.split(codeBlockRegex);
  final matches = codeBlockRegex.allMatches(processed).map((m) => m.group(0)!).toList();

  final StringBuffer result = StringBuffer();
  for (int i = 0; i < parts.length; i++) {
    String outside = parts[i];
    if (outside.isNotEmpty) {
      // (a) Clean inline \( ... \) delimiters
      outside = outside.replaceAllMapped(
        RegExp(r'\\\(\s*([\s\S]*?)\s*\\\)'),
        (m) => _cleanInlineMath(m[1] ?? ''),
      );

      // (b) Clean single-line $ ... $ inline math (ignoring plain currency amounts like $50)
      outside = outside.replaceAllMapped(
        RegExp(r'(?<!\$)\$(?!\$)([^\n\$]+?)(?<!\$)\$(?!\$)'),
        (m) {
          final content = m[1]?.trim() ?? '';
          if (RegExp(r'^\d+(\.\d+)?$').hasMatch(content)) {
            return '\$$content\$';
          }
          return _cleanInlineMath(content);
        },
      );

      // (c) Clean any raw LaTeX that appears directly in choices or sentences
      outside = _cleanInlineMath(outside);
    }
    result.write(outside);

    if (i < matches.length) {
      result.write(matches[i]);
    }
  }

  return result.toString();
}

/// Cleans inline math expressions, fractions, roots, and LaTeX tokens into crisp typography
String _cleanInlineMath(String text) {
  if (text.isEmpty) return text;
  String res = text;
  res = _replaceFractions(res);
  res = _replaceSqrt(res);
  res = _cleanMathSymbols(res);
  return res;
}

/// Robust brace matcher for LaTeX parameters
int _findMatchingBrace(String text, int openIndex) {
  int depth = 0;
  for (int i = openIndex; i < text.length; i++) {
    if (text[i] == '{') {
      depth++;
    } else if (text[i] == '}') {
      depth--;
      if (depth == 0) {
        return i;
      }
    }
  }
  return -1;
}

/// Replaces \frac{A}{B}, \dfrac{A}{B}, \tfrac{A}{B} with unicode fractions or (A)/(B)
String _replaceFractions(String input) {
  int index = 0;
  int guard = 0;
  while (guard < 100) {
    guard++;
    final fracIndex = input.indexOf(RegExp(r'\\[dts]?frac'), index);
    if (fracIndex == -1) break;

    final match = RegExp(r'^\\[dts]?frac\s*').firstMatch(input.substring(fracIndex));
    if (match == null) {
      index = fracIndex + 5;
      continue;
    }

    int cursor = fracIndex + match.end;

    // Extract Numerator
    String num = '';
    int endFirstArg = cursor;
    if (cursor < input.length && input[cursor] == '{') {
      final closing = _findMatchingBrace(input, cursor);
      if (closing != -1) {
        num = input.substring(cursor + 1, closing);
        endFirstArg = closing + 1;
      } else {
        index = fracIndex + match.end;
        continue;
      }
    } else if (cursor < input.length && !RegExp(r'\s').hasMatch(input[cursor])) {
      num = input[cursor];
      endFirstArg = cursor + 1;
    } else {
      index = fracIndex + match.end;
      continue;
    }

    // Skip whitespace between args
    while (endFirstArg < input.length && RegExp(r'\s').hasMatch(input[endFirstArg])) {
      endFirstArg++;
    }

    // Extract Denominator
    String den = '';
    int endSecondArg = endFirstArg;
    if (endFirstArg < input.length && input[endFirstArg] == '{') {
      final closing = _findMatchingBrace(input, endFirstArg);
      if (closing != -1) {
        den = input.substring(endFirstArg + 1, closing);
        endSecondArg = closing + 1;
      } else {
        index = fracIndex + match.end;
        continue;
      }
    } else if (endFirstArg < input.length && !RegExp(r'\s').hasMatch(input[endFirstArg])) {
      den = input[endFirstArg];
      endSecondArg = endFirstArg + 1;
    } else {
      index = fracIndex + match.end;
      continue;
    }

    // Recursively process nested fractions inside numerator & denominator
    num = _replaceFractions(num).trim();
    den = _replaceFractions(den).trim();

    final formatted = _formatFraction(num, den);
    input = input.substring(0, fracIndex) + formatted + input.substring(endSecondArg);
    index = fracIndex + formatted.length;
  }
  return input;
}

/// Converts fractions into standard unicode glyphs or clean (num)/(den) format
String _formatFraction(String num, String den) {
  num = num.trim();
  den = den.trim();

  // Common Unicode fractions
  if (num == '1' && den == '2') return '½';
  if (num == '1' && den == '3') return '⅓';
  if (num == '2' && den == '3') return '⅔';
  if (num == '1' && den == '4') return '¼';
  if (num == '3' && den == '4') return '¾';
  if (num == '1' && den == '5') return '⅕';
  if (num == '2' && den == '5') return '⅖';
  if (num == '3' && den == '5') return '⅗';
  if (num == '4' && den == '5') return '⅘';
  if (num == '1' && den == '6') return '⅙';
  if (num == '5' && den == '6') return '⅚';
  if (num == '1' && den == '7') return '⅐';
  if (num == '1' && den == '8') return '⅛';
  if (num == '3' && den == '8') return '⅜';
  if (num == '5' && den == '8') return '⅝';
  if (num == '7' && den == '8') return '⅞';
  if (num == '1' && den == '9') return '⅑';
  if (num == '1' && den == '10') return '⅒';

  // Multi-term handling with parentheses
  final bool wrapNum = (num.contains('+') || num.contains('-') || num.contains(' ')) &&
      !num.startsWith('(') &&
      !RegExp(r'^[0-9a-zA-Z]+$').hasMatch(num);
  final bool wrapDen = (den.contains('+') || den.contains('-') || den.contains(' ') || den.contains('/')) &&
      !den.startsWith('(') &&
      !RegExp(r'^[0-9a-zA-Z]+$').hasMatch(den);

  final formattedNum = wrapNum ? '($num)' : num;
  final formattedDen = wrapDen ? '($den)' : den;

  return '$formattedNum/$formattedDen';
}

/// Replaces \sqrt{x} or \sqrt[n]{x} with √(x) or ⁿ√(x)
String _replaceSqrt(String input) {
  int index = 0;
  int guard = 0;
  while (guard < 100) {
    guard++;
    final sqrtIndex = input.indexOf(r'\sqrt', index);
    if (sqrtIndex == -1) break;

    int cursor = sqrtIndex + 5;
    String degree = '';

    // Check for optional root degree [n]
    if (cursor < input.length && input[cursor] == '[') {
      final closeBracket = input.indexOf(']', cursor);
      if (closeBracket != -1) {
        degree = input.substring(cursor + 1, closeBracket).trim();
        cursor = closeBracket + 1;
      }
    }

    // Skip whitespace
    while (cursor < input.length && RegExp(r'\s').hasMatch(input[cursor])) {
      cursor++;
    }

    String inner = '';
    int endArg = cursor;
    if (cursor < input.length && input[cursor] == '{') {
      final closing = _findMatchingBrace(input, cursor);
      if (closing != -1) {
        inner = input.substring(cursor + 1, closing);
        endArg = closing + 1;
      } else {
        index = sqrtIndex + 5;
        continue;
      }
    } else if (cursor < input.length && !RegExp(r'\s').hasMatch(input[cursor])) {
      inner = input[cursor];
      endArg = cursor + 1;
    } else {
      index = sqrtIndex + 5;
      continue;
    }

    inner = _cleanMathSymbols(_replaceFractions(inner).trim());

    String degPrefix = '';
    if (degree.isNotEmpty) {
      degPrefix = _toSuperscript(degree);
    }

    String formattedSqrt;
    if (inner.length == 1 || RegExp(r'^[0-9a-zA-Z]+$').hasMatch(inner)) {
      formattedSqrt = '$degPrefix√$inner';
    } else {
      formattedSqrt = '$degPrefix√($inner)';
    }

    input = input.substring(0, sqrtIndex) + formattedSqrt + input.substring(endArg);
    index = sqrtIndex + formattedSqrt.length;
  }
  return input;
}

/// Converts Greek letters, operators, exponents, subscripts, and formatting macros into unicode math
String _cleanMathSymbols(String text) {
  if (text.isEmpty) return text;
  String result = text;

  // 1. Text commands: \text{abc}, \mathrm{abc}, \mathbf{abc}, etc.
  result = result.replaceAllMapped(
    RegExp(r'\\(text|mathrm|mathbf|mathit|operatorname|boldsymbol|textbf)\{([^}]*)\}'),
    (match) => match[2] ?? '',
  );

  // 2. Blackboard bold sets
  result = result.replaceAll(r'\mathbb{R}', 'ℝ');
  result = result.replaceAll(r'\mathbb{N}', 'ℕ');
  result = result.replaceAll(r'\mathbb{Z}', 'ℤ');
  result = result.replaceAll(r'\mathbb{Q}', 'ℚ');
  result = result.replaceAll(r'\mathbb{C}', 'ℂ');

  // 3. Brackets & sizing
  result = result.replaceAll(r'\left(', '(');
  result = result.replaceAll(r'\right)', ')');
  result = result.replaceAll(r'\left[', '[');
  result = result.replaceAll(r'\right]', ']');
  result = result.replaceAll(r'\left\{', '{');
  result = result.replaceAll(r'\right\}', '}');
  result = result.replaceAll(r'\left|', '|');
  result = result.replaceAll(r'\right|', '|');
  result = result.replaceAll(r'\{', '{');
  result = result.replaceAll(r'\}', '}');

  // 4. Greek Letters
  final greekMap = {
    r'\Delta': 'Δ',
    r'\delta': 'δ',
    r'\alpha': 'α',
    r'\beta': 'β',
    r'\gamma': 'γ',
    r'\Gamma': 'Γ',
    r'\theta': 'θ',
    r'\Theta': 'Θ',
    r'\lambda': 'λ',
    r'\Lambda': 'Λ',
    r'\mu': 'μ',
    r'\pi': 'π',
    r'\Pi': 'Π',
    r'\sigma': 'σ',
    r'\Sigma': 'Σ',
    r'\omega': 'ω',
    r'\Omega': 'Ω',
    r'\phi': 'φ',
    r'\Phi': 'Φ',
    r'\epsilon': 'ε',
    r'\varepsilon': 'ε',
    r'\tau': 'τ',
    r'\rho': 'ρ',
  };
  greekMap.forEach((k, v) {
    result = result.replaceAll(k, v);
  });

  // 5. Operators & Math symbols
  final symbolMap = {
    r'\pm': '±',
    r'\mp': '∓',
    r'\times': '×',
    r'\cdot': '·',
    r'\div': '÷',
    r'\approx': '≈',
    r'\neq': '≠',
    r'\ne': '≠',
    r'\leq': '≤',
    r'\le': '≤',
    r'\geq': '≥',
    r'\ge': '≥',
    r'\ll': '≪',
    r'\gg': '≫',
    r'\equiv': '≡',
    r'\sim': '∼',
    r'\infty': '∞',
    r'\degree': '°',
    r'^{\circ}': '°',
    r'^\circ': '°',
    r'\angle': '∠',
    r'\perp': '⊥',
    r'\parallel': '∥',
    r'\in': '∈',
    r'\notin': '∉',
    r'\subset': '⊂',
    r'\subseteq': '⊆',
    r'\cup': '∪',
    r'\cap': '∩',
    r'\forall': '∀',
    r'\exists': '∃',
    r'\rightarrow': '→',
    r'\to': '→',
    r'\leftarrow': '←',
    r'\Rightarrow': '⇒',
    r'\implies': '⇒',
    r'\Leftrightarrow': '⇔',
    r'\iff': '⇔',
    r'\sum': '∑',
    r'\prod': '∏',
    r'\int': '∫',
    r'\iint': '∬',
    r'\iiint': '∭',
    r'\partial': '∂',
    r'\nabla': '∇',
  };
  symbolMap.forEach((k, v) {
    result = result.replaceAll(k, v);
  });

  // 6. Whitespace macros
  result = result.replaceAll(r'\,', ' ');
  result = result.replaceAll(r'\:', ' ');
  result = result.replaceAll(r'\;', ' ');
  result = result.replaceAll(r'\!', '');
  result = result.replaceAll(r'\quad', '  ');
  result = result.replaceAll(r'\qquad', '   ');

  // 7. Superscripts like ^{2}, ^2, ^{-1}, ^{n}
  result = result.replaceAllMapped(
    RegExp(r'\^\{([^}]+)\}'),
    (m) => _toSuperscript(m[1] ?? ''),
  );
  result = result.replaceAllMapped(
    RegExp(r'\^([0-9a-zA-Z\+\-\=])'),
    (m) => _toSuperscript(m[1] ?? ''),
  );

  // 8. Subscripts like _{1}, _1, _{n}
  result = result.replaceAllMapped(
    RegExp(r'_\{([^}]+)\}'),
    (m) => _toSubscript(m[1] ?? ''),
  );
  result = result.replaceAllMapped(
    RegExp(r'_([0-9a-zA-Z\+\-\=])'),
    (m) => _toSubscript(m[1] ?? ''),
  );

  // 9. Clean remaining common math function backslashes (\sin, \cos, etc.)
  result = result.replaceAllMapped(
    RegExp(r'\\(sin|cos|tan|cot|sec|csc|log|ln|lim|exp|det|min|max|deg)\b'),
    (m) => m[1] ?? '',
  );

  return result;
}

String _toSuperscript(String str) {
  const map = {
    '0': '⁰', '1': '¹', '2': '²', '3': '³', '4': '⁴',
    '5': '⁵', '6': '⁶', '7': '⁷', '8': '⁸', '9': '⁹',
    '+': '⁺', '-': '⁻', '=': '⁼', '(': '⁽', ')': '⁾',
    'n': 'ⁿ', 'i': 'ⁱ', 'x': 'ˣ', 'y': 'ʸ', 'a': 'ᵃ',
    'b': 'ᵇ', 'c': 'ᶜ', 'd': 'ᵈ', 'e': 'ᵉ', 'm': 'ᵐ',
    'k': 'ᵏ', 't': 'ᵗ',
  };
  return str.split('').map((c) => map[c] ?? c).join();
}

String _toSubscript(String str) {
  const map = {
    '0': '₀', '1': '₁', '2': '₂', '3': '₃', '4': '₄',
    '5': '₅', '6': '₆', '7': '₇', '8': '₈', '9': '₉',
    '+': '₊', '-': '₋', '=': '₌', '(': '₍', ')': '₎',
    'a': 'ₐ', 'e': 'ₑ', 'o': 'ₒ', 'x': 'ₓ', 'i': 'ᵢ',
    'j': 'ⱼ', 'k': 'ₖ', 'n': 'ₙ', 'm': 'ₘ', 'p': 'ₚ',
    't': 'ₜ', 'r': 'ᵣ', 'u': 'ᵤ', 'v': 'ᵥ',
  };
  return str.split('').map((c) => map[c] ?? c).join();
}
