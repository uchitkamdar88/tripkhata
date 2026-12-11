import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tripkhata_colors.dart';
import '../../core/theme/tripkhata_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../domain/engine/validators.dart';
import '../../state/app_providers.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _nameController = TextEditingController();
  int _selectedAvatarIndex = 0;
  String? _nameError;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final err = DomainValidators.validateProfileName(_nameController.text);
    if (err != null) {
      setState(() => _nameError = err);
      return;
    }
    setState(() {
      _nameError = null;
      _saving = true;
    });
    try {
      await ref.read(tripRepositoryProvider).saveProfile(
            name: _nameController.text.trim(),
            avatarIndex: _selectedAvatarIndex,
          );
      if (mounted) {
        context.go('/trips');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _nameError = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tk = context.tkColors;
    final width = MediaQuery.sizeOf(context).width;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: TripKhataTheme.spaceMd,
              vertical: TripKhataTheme.spaceLg,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 448),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const BrandLogo(size: 48, borderRadius: 14),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'TripKhata',
                          style: textTheme.headlineLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: TripKhataTheme.spaceMd),
                  Text(
                    'Travel together. Settle fairly.',
                    style: width >= 600
                        ? textTheme.displayLarge
                        : textTheme.displayMedium,
                  ),
                  const SizedBox(height: TripKhataTheme.spaceSm),
                  Text(
                    'A free, clear shared ledger for group trips in ₹—no spreadsheets, no awkward math.',
                    style: textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: TripKhataTheme.spaceLg),
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        _BenefitRow(
                          icon: Icons.calendar_today_outlined,
                          title: 'Track daily shared spends',
                          subtitle:
                              'Log who paid for stays, meals, and fuel day by day.',
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Divider(),
                        ),
                        _BenefitRow(
                          icon: Icons.call_split_outlined,
                          title: 'Split any way',
                          subtitle:
                              'Equal, exact amounts, percentages, or shares with instant checks.',
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Divider(),
                        ),
                        _BenefitRow(
                          icon: Icons.summarize_outlined,
                          title: 'Get a clean final report',
                          subtitle:
                              'Minimal-transfer settlements and a printable PDF summary.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: TripKhataTheme.spaceLg),
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Set up your local profile',
                          style: textTheme.titleLarge,
                        ),
                        const SizedBox(height: TripKhataTheme.spaceSm),
                        AppTextField(
                          label: 'Your name',
                          controller: _nameController,
                          hintText: 'e.g. Uchit',
                          isRequired: true,
                          maxLength: DomainValidators.maxMemberNameLength,
                          errorText: _nameError,
                          textInputAction: TextInputAction.done,
                          onChanged: (_) {
                            if (_nameError != null) {
                              setState(() => _nameError = null);
                            } else {
                              setState(() {});
                            }
                          },
                          onSubmitted: (_) => _submit(),
                        ),
                        const SizedBox(height: TripKhataTheme.spaceMd),
                        Text(
                          'Choose avatar color',
                          style: textTheme.labelMedium,
                        ),
                        const SizedBox(height: TripKhataTheme.spaceSm),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (var i = 0; i < tk.avatarPalette.length; i++)
                              Semantics(
                                button: true,
                                selected: i == _selectedAvatarIndex,
                                label: 'Avatar color ${i + 1}',
                                child: InkWell(
                                  onTap: () =>
                                      setState(() => _selectedAvatarIndex = i),
                                  customBorder: const CircleBorder(),
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: i == _selectedAvatarIndex
                                            ? scheme.primary
                                            : Colors.transparent,
                                        width: 2.5,
                                      ),
                                    ),
                                    child: MemberAvatar(
                                      name: _nameController.text.trim().isEmpty
                                          ? 'U'
                                          : _nameController.text.trim(),
                                      colorIndex: i,
                                      size: 40,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: TripKhataTheme.spaceMd),
                        AppButton(
                          label: 'Continue to My Trips',
                          icon: Icons.arrow_forward,
                          expanded: true,
                          isLoading: _saving,
                          onPressed: _submit,
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: Text(
                            'Works 100% offline on this device. No sign-in required.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(TripKhataTheme.radiusMd),
          ),
          child: Icon(icon, size: 20, color: scheme.primary),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: textTheme.titleLarge),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
