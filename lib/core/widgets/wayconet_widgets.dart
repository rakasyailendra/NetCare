import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../theme/app_colors.dart';
import '../theme/app_design_tokens.dart';

String formatRupiah(num amount) {
  final formatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  return formatter.format(amount);
}

String formatRupiahCompact(num amount) {
  if (amount.abs() >= 1000000000) {
    final v = (amount / 1000000000).toStringAsFixed(1).replaceAll('.', ',');
    return 'Rp $v M';
  }
  if (amount.abs() >= 1000000) {
    final v = (amount / 1000000).toStringAsFixed(1).replaceAll('.', ',');
    return 'Rp $v jt';
  }
  if (amount.abs() >= 1000) {
    final v = (amount / 1000).toStringAsFixed(0);
    return 'Rp $v rb';
  }
  return formatRupiah(amount);
}

String formatDateTime(String? iso) {
  if (iso == null || iso.isEmpty) return '-';
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  return DateFormat('dd/MM/yyyy HH:mm').format(parsed.toLocal());
}

String formatDateTimeWib(String? iso) {
  if (iso == null || iso.isEmpty) return '-';
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  return '${DateFormat('dd/MM/yyyy HH:mm:ss').format(parsed.toLocal())} WIB';
}

String formatTimeOnly(
  String? iso, {
  bool withWib = false,
  bool withSeconds = false,
}) {
  if (iso == null || iso.isEmpty) return '—';
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  final pattern = withSeconds ? 'HH:mm:ss' : 'HH:mm';
  final t = DateFormat(pattern).format(parsed.toLocal());
  return withWib ? '$t WIB' : t;
}

String formatDateId(String? iso, {bool withDayName = false}) {
  if (iso == null || iso.isEmpty) return '-';
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  try {
    return DateFormat(withDayName ? 'EEEE, d MMM yyyy' : 'd MMM yyyy', 'id_ID')
        .format(parsed.toLocal());
  } catch (_) {
    return DateFormat('dd MMM yyyy').format(parsed.toLocal());
  }
}

String formatDistance(int? meters) {
  if (meters == null) return '-';
  if (meters >= 1000) {
    return '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
  }
  return '$meters m';
}

String formatWaitingMinutes(int minutes) {
  if (minutes < 60) return '$minutes mnt';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return '$h j ${m.toString().padLeft(2, '0')} mnt';
}

String getInitials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return 'W';
  if (parts.length == 1) {
    return parts.first
        .substring(0, parts.first.length >= 2 ? 2 : 1)
        .toUpperCase();
  }
  return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
}

/// Bespoke Wayconet Brand Mark — crisp geometric 'W' waveform + signal node
/// inside a precision-bordered brand squircle.
class WayconetBrandLogo extends StatelessWidget {
  final double size;
  final Color bgColor;
  final bool elevated;

  const WayconetBrandLogo({
    super.key,
    this.size = 36,
    this.bgColor = AppColors.actionPrimary,
    this.elevated = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(size * 0.26),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
          width: 1,
        ),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: AppColors.brandHero.withValues(alpha: 0.24),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : [
                BoxShadow(
                  color: AppColors.brandHero.withValues(alpha: 0.14),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: CustomPaint(
        painter: _WayconetWPainter(),
      ),
    );
  }
}

class _WayconetWPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Subtle geometric inner signal arc at top center
    final arcPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.38)
      ..strokeWidth = w * 0.052
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final arcRect = Rect.fromCenter(
      center: Offset(w * 0.50, h * 0.30),
      width: w * 0.30,
      height: h * 0.22,
    );
    canvas.drawArc(arcRect, -2.55, 1.96, false, arcPaint);

    // Precision geometric 'W' mark
    final strokePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = w * 0.088
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(w * 0.21, h * 0.38)
      ..lineTo(w * 0.35, h * 0.72)
      ..lineTo(w * 0.50, h * 0.45)
      ..lineTo(w * 0.65, h * 0.72)
      ..lineTo(w * 0.79, h * 0.38);

    canvas.drawPath(path, strokePaint);

    // Crisp core network node above the center vertex
    final dotPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.285),
      w * 0.055,
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class InitialsAvatar extends StatelessWidget {
  final String name;
  final double radius;
  final Color? bgColor;
  final Color? fgColor;

  const InitialsAvatar({
    super.key,
    required this.name,
    this.radius = 16,
    this.bgColor,
    this.fgColor,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedBg = bgColor ?? AppColors.actionPrimarySubtle;
    final resolvedFg = fgColor ?? AppColors.actionPrimaryText;
    return Container(
      width: radius * 2,
      height: radius * 2,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: resolvedBg,
        shape: BoxShape.circle,
        border: Border.all(
          color: resolvedFg.withValues(alpha: 0.14),
          width: 1,
        ),
      ),
      child: Text(
        getInitials(name),
        style: TextStyle(
          fontSize: radius * 0.66,
          fontWeight: FontWeight.w600,
          color: resolvedFg,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// Crisp Stripe-inspired architectural surface card with hairline borders,
/// whisper ambient shadow, and optional hover micro-interaction.
class WayconetCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double borderWidth;
  final double radius;
  final bool elevated;
  final bool interactive;
  final VoidCallback? onTap;

  const WayconetCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.borderColor,
    this.borderWidth = 1,
    this.radius = AppRadius.lg,
    this.elevated = true,
    this.interactive = false,
    this.onTap,
  });

  @override
  State<WayconetCard> createState() => _WayconetCardState();
}

class _WayconetCardState extends State<WayconetCard> {
  bool _hovered = false;

  bool get _canHover => widget.interactive || widget.onTap != null;

  @override
  Widget build(BuildContext context) {
    final defaultBorder = widget.borderColor ?? AppColors.borderDefault;
    final activeBorder = widget.borderColor ??
        AppColors.actionPrimary.withValues(alpha: 0.30);

    final content = AnimatedContainer(
      duration: AppMotion.fast,
      curve: AppMotion.standard,
      decoration: BoxDecoration(
        color: widget.color ?? AppColors.bgSurface,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
          color: (_canHover && _hovered) ? activeBorder : defaultBorder,
          width: widget.borderWidth,
        ),
        boxShadow: widget.elevated
            ? ((_canHover && _hovered)
                ? AppShadows.cardHover
                : AppShadows.card)
            : null,
      ),
      child: widget.onTap != null
          ? Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(widget.radius),
              child: InkWell(
                borderRadius: BorderRadius.circular(widget.radius),
                hoverColor: Colors.transparent,
                splashColor: AppColors.actionPrimary.withValues(alpha: 0.05),
                highlightColor: AppColors.actionPrimary.withValues(alpha: 0.03),
                onTap: widget.onTap,
                child: Padding(
                  padding: widget.padding,
                  child: widget.child,
                ),
              ),
            )
          : Padding(
              padding: widget.padding,
              child: widget.child,
            ),
    );

    if (!_canHover) return content;

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: content,
    );
  }
}

/// Subtle animated pulsing indicator dot for real-time status badges.
class _LivePulseDot extends StatefulWidget {
  final Color color;

  const _LivePulseDot({required this.color});

  @override
  State<_LivePulseDot> createState() => _LivePulseDotState();
}

class _LivePulseDotState extends State<_LivePulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 10,
      height: 10,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final v = Curves.easeOut.transform(_ctrl.value);
              return Container(
                width: 6 + (v * 5),
                height: 6 + (v * 5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withValues(alpha: (1 - v) * 0.45),
                ),
              );
            },
          ),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }
}

/// Semantic pill badge with crisp hairline tint border, optional leading dot,
/// and tabular figure alignment.
class StatusBadge extends StatelessWidget {
  final String label;
  final String? semanticKey;
  final bool showDot;
  final double fontSize;
  final bool pulse;

  const StatusBadge({
    super.key,
    required this.label,
    this.semanticKey,
    this.showDot = true,
    this.fontSize = 11.5,
    this.pulse = false,
  });

  static ({Color fg, Color bg, Color dot}) resolveColors(String rawKey) {
    final key = rawKey.toLowerCase().trim();
    if ([
      'valid',
      'terverifikasi',
      'hadir',
      'disetujui',
      'selesai',
      'lunas',
      'aktif',
      'on_duty',
      'normal',
      'sukses',
      'lolos',
      'dalam_radius',
      'terdekat',
      'realtime',
    ].contains(key)) {
      return (
        fg: AppColors.success,
        bg: AppColors.successBg,
        dot: AppColors.successDot
      );
    }
    if ([
      'menunggu',
      'menunggu_verifikasi',
      'ditinjau',
      'ditugaskan',
      'dikerjakan',
      'waspada',
      'sedang',
      'di_luar_radius',
      'terlambat',
    ].contains(key)) {
      return (
        fg: AppColors.warning,
        bg: AppColors.warningBg,
        dot: AppColors.warningDot
      );
    }
    if ([
      'ditolak',
      'alpha',
      'belum_bayar',
      'tunggakan',
      'berhenti',
      'off_duty',
      'kritis',
      'gagal',
      'lokasi_palsu',
      'tinggi',
      'breached',
    ].contains(key)) {
      return (
        fg: AppColors.danger,
        bg: AppColors.dangerBg,
        dot: AppColors.dangerDot
      );
    }
    if ([
      'sakit',
      'baru',
      'instalasi',
      'perbaikan',
      'relokasi',
      'gangguan',
    ].contains(key)) {
      return (
        fg: AppColors.info,
        bg: AppColors.infoBg,
        dot: AppColors.infoDot
      );
    }
    if (['izin', 'khusus_superadmin'].contains(key)) {
      return (
        fg: AppColors.tealStatus,
        bg: AppColors.tealStatusBg,
        dot: AppColors.tealStatus
      );
    }
    return (
      fg: AppColors.neutral,
      bg: AppColors.neutralBg,
      dot: AppColors.textTertiary
    );
  }

  String _prettyLabel(String raw) {
    final cleaned = raw.replaceAll('_', ' ').trim();
    if (cleaned.isEmpty) return '-';
    if (cleaned.contains('·') || cleaned.contains(' ')) {
      return cleaned[0].toUpperCase() + cleaned.substring(1);
    }
    switch (cleaned.toLowerCase()) {
      case 'valid':
        return 'Terverifikasi';
      case 'on duty':
        return 'On-duty';
      case 'off duty':
        return 'Off-duty';
      case 'belum bayar':
        return 'Belum bayar';
      case 'belum mulai':
        return 'Belum mulai';
      default:
        return cleaned[0].toUpperCase() + cleaned.substring(1).toLowerCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = resolveColors(semanticKey ?? label);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: colors.fg.withValues(alpha: 0.14),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            if (pulse)
              _LivePulseDot(color: colors.dot)
            else
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: colors.dot,
                  shape: BoxShape.circle,
                ),
              ),
            const SizedBox(width: 6),
          ],
          Text(
            _prettyLabel(label),
            style: TextStyle(
              color: colors.fg,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              height: 1.15,
              letterSpacing: -0.05,
              fontFeatures: AppTextStyles.tabularFeatures,
            ),
          ),
        ],
      ),
    );
  }
}

/// Editorial underline tab bar with smooth active transition & tabular count chips.
class UnderlineTabItem {
  final String key;
  final String label;
  final int? count;

  const UnderlineTabItem({
    required this.key,
    required this.label,
    this.count,
  });
}

class FigmaUnderlineTabs extends StatelessWidget {
  final List<UnderlineTabItem> tabs;
  final String activeKey;
  final ValueChanged<String> onChanged;
  final Widget? trailing;

  const FigmaUnderlineTabs({
    super.key,
    required this.tabs,
    required this.activeKey,
    required this.onChanged,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderDefault)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: tabs
                    .map(
                      (tab) => _UnderlineTabButton(
                        tab: tab,
                        active: tab.key == activeKey,
                        onTap: () => onChanged(tab.key),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _UnderlineTabButton extends StatefulWidget {
  final UnderlineTabItem tab;
  final bool active;
  final VoidCallback onTap;

  const _UnderlineTabButton({
    required this.tab,
    required this.active,
    required this.onTap,
  });

  @override
  State<_UnderlineTabButton> createState() => _UnderlineTabButtonState();
}

class _UnderlineTabButtonState extends State<_UnderlineTabButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    final textColor = active
        ? AppColors.actionPrimary
        : (_hovered ? AppColors.textPrimary : AppColors.textSecondary);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.standard,
          padding: const EdgeInsets.fromLTRB(2, 9, 2, 11),
          margin: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? AppColors.actionPrimary : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedDefaultTextStyle(
                duration: AppMotion.fast,
                style: TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontFamilyFallback: AppTextStyles.fontFallback,
                  fontSize: 13.5,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  color: textColor,
                  letterSpacing: -0.1,
                ),
                child: Text(widget.tab.label),
              ),
              if (widget.tab.count != null) ...[
                const SizedBox(width: 7),
                AnimatedContainer(
                  duration: AppMotion.fast,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.actionPrimarySubtle
                        : AppColors.bgMuted,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(
                      color: active
                          ? AppColors.actionPrimary.withValues(alpha: 0.16)
                          : Colors.transparent,
                    ),
                  ),
                  child: Text(
                    '${widget.tab.count}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: active
                          ? AppColors.actionPrimary
                          : AppColors.textSecondary,
                      fontFeatures: AppTextStyles.tabularFeatures,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Editorial KPI metric card with subtle tinted medallion icon, tabular numeral
/// typography, and hover elevation polish.
class StatMetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String? valueSuffix;
  final String? subtitle;
  final Color? subtitleColor;
  final IconData icon;
  final Color accentColor;
  final Color accentBg;
  final Widget? footer;
  final VoidCallback? onTap;

  const StatMetricCard({
    super.key,
    required this.title,
    required this.value,
    this.valueSuffix,
    this.subtitle,
    this.subtitleColor,
    required this.icon,
    this.accentColor = AppColors.actionPrimary,
    this.accentBg = AppColors.actionPrimarySubtle,
    this.footer,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return WayconetCard(
      padding: const EdgeInsets.all(18),
      interactive: true,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                    letterSpacing: -0.05,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: accentBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.14),
                  ),
                ),
                child: Icon(icon, color: accentColor, size: 15),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  style: AppTextStyles.kpiValue,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (valueSuffix != null) ...[
                const SizedBox(width: 5),
                Text(
                  valueSuffix!,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textTertiary,
                    fontFeatures: AppTextStyles.tabularFeatures,
                  ),
                ),
              ],
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: subtitleColor ?? AppColors.textTertiary,
                fontFeatures: AppTextStyles.tabularFeatures,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: 12),
            footer!,
          ],
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? badge;
  final Widget? trailing;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.badge,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 12,
      spacing: 14,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: AppTextStyles.pageTitle),
                if (badge != null) ...[
                  const SizedBox(width: 10),
                  badge!,
                ],
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
        ?trailing,
      ],
    );
  }
}

class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? title;
  final Widget? action;

  const EmptyStateView({
    super.key,
    this.icon = LucideIcons.inbox,
    required this.message,
    this.title,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.bgSubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderDefault),
              ),
              child: Icon(icon, size: 22, color: AppColors.textTertiary),
            ),
            const SizedBox(height: 14),
            if (title != null) ...[
              Text(
                title!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Interactive hover list row / panel container with smooth 140ms state polish.
class WayconetHoverTile extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? hoverColor;
  final double radius;
  final bool selected;
  final bool showBorder;

  const WayconetHoverTile({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.color,
    this.hoverColor,
    this.radius = 10,
    this.selected = false,
    this.showBorder = true,
  });

  @override
  State<WayconetHoverTile> createState() => _WayconetHoverTileState();
}

class _WayconetHoverTileState extends State<WayconetHoverTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.selected
        ? AppColors.bgSelected
        : (_hovered
            ? (widget.hoverColor ?? AppColors.bgSubtle)
            : (widget.color ?? AppColors.bgSurface));
    final border = widget.selected
        ? AppColors.actionPrimary.withValues(alpha: 0.35)
        : (_hovered ? AppColors.borderStrong : AppColors.borderDefault);

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.standard,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(widget.radius),
          border: widget.showBorder ? Border.all(color: border) : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(widget.radius),
          child: InkWell(
            borderRadius: BorderRadius.circular(widget.radius),
            hoverColor: Colors.transparent,
            splashColor: AppColors.actionPrimary.withValues(alpha: 0.05),
            onTap: widget.onTap,
            child: Padding(
              padding: widget.padding,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Editorial dialog header with clean icon medallion and Lucide close button.
class WayconetDialogHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color iconColor;
  final Color iconBg;
  final VoidCallback? onClose;

  const WayconetDialogHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor = AppColors.actionPrimary,
    this.iconBg = AppColors.actionPrimarySubtle,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: iconColor.withValues(alpha: 0.16)),
            ),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.25,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (onClose != null)
          IconButton(
            onPressed: onClose,
            tooltip: 'Tutup',
            icon: const Icon(LucideIcons.x, size: 18, color: AppColors.textTertiary),
            style: IconButton.styleFrom(
              padding: const EdgeInsets.all(6),
              minimumSize: const Size(32, 32),
            ),
          ),
      ],
    );
  }
}

/// Subtle animated skeleton shimmer block for loading states (no jarring spinners).
class WayconetSkeleton extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;

  const WayconetSkeleton({
    super.key,
    this.width,
    required this.height,
    this.radius = 6,
  });

  @override
  State<WayconetSkeleton> createState() => _WayconetSkeletonState();
}

class _WayconetSkeletonState extends State<WayconetSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_ctrl.value);
        final color = Color.lerp(
          AppColors.bgMuted,
          AppColors.borderSubtle.withValues(alpha: 0.55),
          t,
        );
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// Structured loading placeholder matching [StatMetricCard] row layout.
class WayconetSkeletonGrid extends StatelessWidget {
  final int count;

  const WayconetSkeletonGrid({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 900
            ? 4
            : (constraints.maxWidth >= 560 ? 2 : 1);
        final width = (constraints.maxWidth - (cols - 1) * 14) / cols;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: List.generate(
            count,
            (_) => SizedBox(
              width: width,
              child: const WayconetCard(
                padding: EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        WayconetSkeleton(width: 96, height: 12),
                        WayconetSkeleton(width: 28, height: 28, radius: 8),
                      ],
                    ),
                    SizedBox(height: 14),
                    WayconetSkeleton(width: 72, height: 26, radius: 6),
                    SizedBox(height: 10),
                    WayconetSkeleton(width: 130, height: 11),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Structured loading placeholder for lists & tables.
class WayconetSkeletonList extends StatelessWidget {
  final int itemCount;
  final double itemHeight;

  const WayconetSkeletonList({
    super.key,
    this.itemCount = 4,
    this.itemHeight = 82,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        itemCount,
        (i) => Padding(
          padding: EdgeInsets.only(bottom: i == itemCount - 1 ? 0 : 12),
          child: WayconetCard(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              height: itemHeight - 32,
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      WayconetSkeleton(width: 160, height: 14),
                      WayconetSkeleton(width: 74, height: 22, radius: 999),
                    ],
                  ),
                  WayconetSkeleton(width: 240, height: 11),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
