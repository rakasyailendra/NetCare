import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/wayconet_widgets.dart';
import '../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController(text: 'superadmin@wayconet.id');
  final _passwordCtrl = TextEditingController(text: 'password123');
  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _isMobileMode = false;
  bool _showDemoAccounts = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authProvider.notifier).login(
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
          clientType: _isMobileMode ? 'mobile' : 'admin_dashboard',
        );
  }

  void _fillDemo(String email, {required bool mobile}) {
    setState(() {
      _emailCtrl.text = email;
      _passwordCtrl.text = 'password123';
      _isMobileMode = mobile;
    });
  }

  void _switchMode(bool toMobile) {
    if (_isMobileMode == toMobile) return;
    setState(() {
      _isMobileMode = toMobile;
      if (_isMobileMode &&
          (_emailCtrl.text == 'superadmin@wayconet.id' ||
              _emailCtrl.text == 'admin@wayconet.id')) {
        _emailCtrl.text = 'teknisi1@wayconet.id';
      } else if (!_isMobileMode &&
          (_emailCtrl.text.startsWith('teknisi') ||
              _emailCtrl.text.startsWith('pelanggan'))) {
        _emailCtrl.text = 'superadmin@wayconet.id';
      }
    });
  }

  Future<void> _openForgotPasswordDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(22, 20, 14, 0),
        contentPadding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
        actionsPadding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        title: WayconetDialogHeader(
          title: 'Lupa Kata Sandi',
          icon: LucideIcons.keyRound,
          onClose: () => Navigator.pop(ctx),
        ),
        content: const Text(
          'Untuk keamanan akun Admin Dashboard Wayconet, silakan hubungi Superadmin CV Warajaya Solve Techindo untuk melakukan reset kata sandi Anda.',
          style: TextStyle(
            fontSize: 13.5,
            color: AppColors.textSecondary,
            height: 1.55,
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  Future<void> _openApiConfigDialog() async {
    final ctrl = TextEditingController(text: AppConfig.baseUrl);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(22, 20, 14, 0),
        contentPadding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
        actionsPadding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        title: WayconetDialogHeader(
          title: 'Konfigurasi Server API',
          subtitle: 'Ubah endpoint backend Laravel untuk lingkungan lokal/emulator.',
          icon: LucideIcons.server,
          onClose: () => Navigator.pop(ctx),
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Contoh: http://127.0.0.1:8000/api untuk Chrome/Desktop atau http://10.0.2.2:8000/api untuk Emulator Android.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  labelText: 'Base URL API',
                  hintText: 'http://127.0.0.1:8000/api',
                  prefixIcon: Icon(
                    LucideIcons.server,
                    size: 16,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              AppConfig.setBaseUrl(ctrl.text);
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString(kBaseUrlKey, AppConfig.baseUrl);
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('API URL diperbarui: ${AppConfig.baseUrl}'),
                  ),
                );
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroPanel() {
    return Container(
      color: AppColors.brandHero,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Subtle architectural grid & concentric network rings (restrained, no neon)
          const Positioned.fill(
            child: CustomPaint(
              painter: _ArchitecturalGridPainter(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 52, vertical: 44),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Brand top-left lockup
                Row(
                  children: [
                    const WayconetBrandLogo(
                      size: 40,
                      bgColor: AppColors.brandHeroAccent,
                      elevated: true,
                    ),
                    const SizedBox(width: 13),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Wayconet',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.35,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'CV Warajaya Solve Techindo',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.68),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w400,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Spacer(flex: 3),
                // Micro eyebrow badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF7DD3E0),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'PLATFORM OPERASIONAL ISP',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.85,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Pantau kehadiran teknisi dan laporan layanan dari satu tempat.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 29,
                    fontWeight: FontWeight.w600,
                    height: 1.24,
                    letterSpacing: -0.7,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Kendali penuh atas absensi lapangan, penugasan tiket, penagihan pelanggan, dan performa wilayah secara real-time.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 13.5,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 30),
                Container(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
                const SizedBox(height: 24),
                const _HeroFeatureRow(
                  icon: LucideIcons.crosshair,
                  text: 'Absensi tervalidasi GPS, foto selfie, dan waktu server',
                ),
                const SizedBox(height: 16),
                const _HeroFeatureRow(
                  icon: LucideIcons.ticket,
                  text: 'Tiket hanya ditugaskan ke teknisi yang sedang bertugas',
                ),
                const SizedBox(height: 16),
                const _HeroFeatureRow(
                  icon: LucideIcons.chartColumn,
                  text: 'Laporan keuangan dan operasional diperbarui otomatis',
                ),
                const Spacer(flex: 2),
                Text(
                  '© ${DateTime.now().year} CV Warajaya Solve Techindo',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.bgMuted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeTabButton(
              icon: LucideIcons.monitor,
              label: 'Admin Dashboard',
              selected: !_isMobileMode,
              onTap: () => _switchMode(false),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ModeTabButton(
              icon: LucideIcons.smartphone,
              label: 'Aplikasi Mobile',
              selected: _isMobileMode,
              onTap: () => _switchMode(true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormContent(AuthState auth, {required bool isCompact}) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 404),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isCompact) ...[
              Row(
                children: [
                  const WayconetBrandLogo(size: 40, elevated: true),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Wayconet',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.35,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'CV Warajaya Solve Techindo',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 28),
            ],
            _buildModeSwitcher(),
            const SizedBox(height: 24),
            Text(
              _isMobileMode
                  ? 'Masuk ke Aplikasi Mobile'
                  : 'Masuk ke Admin Dashboard',
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                letterSpacing: -0.55,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _isMobileMode
                  ? 'Gunakan akun Teknisi Lapangan atau Pelanggan Wayconet.'
                  : 'Gunakan akun Admin Operasional atau Superadmin.',
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 22),
            if (auth.error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.dangerBg,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        LucideIcons.circleAlert,
                        color: AppColors.danger,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        auth.error!,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontSize: 12.5,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            const Text(
              'Email',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'nadia.kusuma@wayconet.id',
                prefixIcon: Icon(
                  LucideIcons.mail,
                  size: 16,
                  color: AppColors.textTertiary,
                ),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Email wajib diisi';
                if (!v.contains('@')) return 'Format email tidak valid';
                return null;
              },
            ),
            const SizedBox(height: 16),
            const Text(
              'Kata sandi',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _passwordCtrl,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                hintText: '••••••••••••',
                prefixIcon: const Icon(
                  LucideIcons.lock,
                  size: 16,
                  color: AppColors.textTertiary,
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
                    size: 17,
                    color: AppColors.textTertiary,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Kata sandi wajib diisi' : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                SizedBox(
                  height: 20,
                  width: 20,
                  child: Checkbox(
                    value: _rememberMe,
                    onChanged: (v) => setState(() => _rememberMe = v ?? true),
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Ingat saya di perangkat ini',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: _openForgotPasswordDialog,
                  child: const Text(
                    'Lupa kata sandi?',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 46,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                onPressed: auth.isLoading ? null : _submit,
                child: auth.isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Masuk'),
                          SizedBox(width: 8),
                          Icon(LucideIcons.arrowRight, size: 16),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 20),
            Container(height: 1, color: AppColors.borderSubtle),
            const SizedBox(height: 12),
            // Collapsible Quick Demo Account Picker
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: () =>
                  setState(() => _showDemoAccounts = !_showDemoAccounts),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      LucideIcons.keyRound,
                      size: 14,
                      color: AppColors.textTertiary,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      _showDemoAccounts
                          ? 'Sembunyikan Akun Demo'
                          : 'Isi Cepat Akun Demo',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Icon(
                      _showDemoAccounts
                          ? LucideIcons.chevronUp
                          : LucideIcons.chevronDown,
                      size: 14,
                      color: AppColors.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
            if (_showDemoAccounts) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  _DemoAccountPill(
                    label: 'Superadmin (Nadia)',
                    dotColor: AppColors.actionPrimary,
                    selected: _emailCtrl.text == 'superadmin@wayconet.id',
                    onTap: () =>
                        _fillDemo('superadmin@wayconet.id', mobile: false),
                  ),
                  _DemoAccountPill(
                    label: 'Admin Ops (Sinta)',
                    dotColor: AppColors.infoDot,
                    selected: _emailCtrl.text == 'admin@wayconet.id',
                    onTap: () => _fillDemo('admin@wayconet.id', mobile: false),
                  ),
                  _DemoAccountPill(
                    label: 'Teknisi 1 (On-Duty)',
                    dotColor: AppColors.successDot,
                    selected: _emailCtrl.text == 'teknisi1@wayconet.id',
                    onTap: () =>
                        _fillDemo('teknisi1@wayconet.id', mobile: true),
                  ),
                  _DemoAccountPill(
                    label: 'Teknisi 2 (Menunggu Verif)',
                    dotColor: AppColors.warningDot,
                    selected: _emailCtrl.text == 'teknisi2@wayconet.id',
                    onTap: () =>
                        _fillDemo('teknisi2@wayconet.id', mobile: true),
                  ),
                  _DemoAccountPill(
                    label: 'Teknisi 3 (Belum Absen)',
                    dotColor: AppColors.dangerDot,
                    selected: _emailCtrl.text == 'teknisi3@wayconet.id',
                    onTap: () =>
                        _fillDemo('teknisi3@wayconet.id', mobile: true),
                  ),
                  _DemoAccountPill(
                    label: 'Pelanggan 1 (Dewi)',
                    dotColor: AppColors.tealStatus,
                    selected: _emailCtrl.text == 'pelanggan1@wayconet.id',
                    onTap: () =>
                        _fillDemo('pelanggan1@wayconet.id', mobile: true),
                  ),
                  _DemoAccountPill(
                    label: 'Pelanggan 2 (Wahyu)',
                    dotColor: AppColors.tealStatus,
                    selected: _emailCtrl.text == 'pelanggan2@wayconet.id',
                    onTap: () =>
                        _fillDemo('pelanggan2@wayconet.id', mobile: true),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final width = MediaQuery.of(context).size.width;
    final isWide = width >= 860;

    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      body: isWide
          ? Row(
              children: [
                Expanded(flex: 44, child: _buildHeroPanel()),
                Expanded(
                  flex: 56,
                  child: Stack(
                    children: [
                      Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 44,
                            vertical: 32,
                          ),
                          child: _buildFormContent(auth, isCompact: false),
                        ),
                      ),
                      Positioned(
                        top: 18,
                        right: 18,
                        child: Tooltip(
                          message: 'Pengaturan URL Server API',
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              minimumSize: const Size(0, 34),
                              foregroundColor: AppColors.textSecondary,
                            ),
                            onPressed: _openApiConfigDialog,
                            icon: const Icon(LucideIcons.server, size: 14),
                            label: const Text(
                              'Server API',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : SafeArea(
              child: Stack(
                children: [
                  Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: _buildFormContent(auth, isCompact: true),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: IconButton(
                      tooltip: 'Pengaturan URL Server API',
                      onPressed: _openApiConfigDialog,
                      icon: const Icon(
                        LucideIcons.server,
                        color: AppColors.textTertiary,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.standard,
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.bgSurface : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: selected ? AppColors.borderDefault : Colors.transparent,
            ),
            boxShadow: selected ? AppShadows.card : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: selected
                    ? AppColors.actionPrimary
                    : AppColors.textSecondary,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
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

class _DemoAccountPill extends StatefulWidget {
  final String label;
  final Color dotColor;
  final bool selected;
  final VoidCallback onTap;

  const _DemoAccountPill({
    required this.label,
    required this.dotColor,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_DemoAccountPill> createState() => _DemoAccountPillState();
}

class _DemoAccountPillState extends State<_DemoAccountPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: widget.selected
                ? AppColors.bgSelected
                : (_hovered ? AppColors.bgSubtle : AppColors.bgSurface),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: widget.selected
                  ? AppColors.actionPrimary.withValues(alpha: 0.45)
                  : (_hovered
                      ? AppColors.borderStrong
                      : AppColors.borderDefault),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: widget.dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight:
                      widget.selected ? FontWeight.w600 : FontWeight.w500,
                  color: widget.selected
                      ? AppColors.actionPrimaryText
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroFeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _HeroFeatureRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.brandHeroAccent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Icon(icon, color: const Color(0xFFB5E4EC), size: 16),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

/// Restrained architectural hairline grid + subtle concentric telemetry arcs
/// painted directly on Wayconet's existing dark-teal hero canvas.
class _ArchitecturalGridPainter extends CustomPainter {
  const _ArchitecturalGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.045)
      ..strokeWidth = 1;

    const step = 44.0;
    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    final center = Offset(size.width * 0.92, size.height * 0.88);
    for (final r in [120.0, 210.0, 310.0]) {
      canvas.drawCircle(center, r, ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
