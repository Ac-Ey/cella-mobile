part of '../../screens/report_screen.dart';

/// Persistent gradient header shared by the category and details steps,
/// with the privacy/encryption reassurance badge and step progress bar.
class _ReportHeader extends StatelessWidget {
  const _ReportHeader({
    required this.showProgress,
    required this.stepIndex,
    required this.onBack,
  });

  final bool showProgress;
  final int stepIndex;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final ink = headerForeground(context);
    return Container(
      width: double.infinity,
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: -40,
            right: -30,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kTitanium.withValues(alpha: 0.12),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: onBack,
                        icon: Icon(Icons.arrow_back_ios_new, color: ink),
                      ),
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: kTitanium.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          color: ink,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Report Incident',
                              style: TextStyle(
                                color: ink,
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'No account needed · Always anonymous',
                              style: TextStyle(
                                color: ink.withValues(alpha: 0.7),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: kTitanium.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.lock_rounded,
                                color: ink.withValues(alpha: 0.85),
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'No IP address or device ID is logged. Reports '
                                  'are end-to-end encrypted.',
                                  style: TextStyle(
                                    color: ink.withValues(alpha: 0.85),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (showProgress) ...[
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              for (int i = 0; i < 2; i++) ...[
                                if (i > 0) const SizedBox(width: 6),
                                Expanded(
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: i <= stepIndex
                                          ? ink
                                          : kTitanium.withValues(alpha: 0.35),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Step 1: category selection grid.
class _CategoryStep extends StatelessWidget {
  const _CategoryStep({
    super.key,
    required this.selectedId,
    required this.onSelect,
  });

  final String? selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'What type of incident are you reporting?',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        for (int i = 0; i < _kCategories.length; i += 2)
          Padding(
            padding: EdgeInsets.only(
              bottom: i + 2 < _kCategories.length ? 12 : 0,
            ),
            child: Row(
              children: [
                Expanded(
                  child: _CategoryCard(
                    category: _kCategories[i],
                    selected: selectedId == _kCategories[i].id,
                    onTap: () => onSelect(_kCategories[i].id),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _CategoryCard(
                    category: _kCategories[i + 1],
                    selected: selectedId == _kCategories[i + 1].id,
                    onTap: () => onSelect(_kCategories[i + 1].id),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final _IncidentCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final iconColor =
        Theme.of(context).iconTheme.color ?? colorScheme.onSurface;
    final borderColor = Theme.of(context).brightness == Brightness.dark
        ? Colors.white24
        : Colors.black12;
    return Material(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            color: selected
                ? colorScheme.primary.withValues(alpha: 0.12)
                : colorScheme.surface,
            border: Border.all(
              color: selected ? colorScheme.primary : borderColor,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(category.icon, color: category.iconColor, size: 22),
              ),
              const SizedBox(height: 14),
              Text(
                category.label,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-width action button that visually enables/disables based on
/// whether the flow can proceed.
class _PrimaryActionButton extends StatelessWidget {
  const _PrimaryActionButton({
    required this.label,
    required this.enabled,
    required this.color,
    required this.onPressed,
    this.foregroundColor = Colors.white,
    this.isLoading = false,
    this.loadingLabel = '',
  });

  final String label;
  final bool enabled;
  final Color color;
  final Color foregroundColor;
  final VoidCallback? onPressed;
  final bool isLoading;
  final String loadingLabel;

  @override
  Widget build(BuildContext context) {
    final active = enabled && !isLoading;
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: active ? onPressed : null,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: enabled
                ? color
                : colorScheme.onSurface.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: enabled ? Border.all(color: kTitanium, width: 1.5) : null,
            boxShadow: enabled && !isLoading
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: isLoading
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          foregroundColor,
                        ),
                      ),
                    ),
                    if (loadingLabel.isNotEmpty) ...[
                      const SizedBox(width: 12),
                      Text(
                        loadingLabel,
                        style: TextStyle(
                          color: foregroundColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                )
              : Text(
                  label,
                  style: TextStyle(
                    color: enabled
                        ? foregroundColor
                        : colorScheme.onSurfaceVariant,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Step 2: optional description and anonymity confirmation.
class _DetailsStep extends StatelessWidget {
  const _DetailsStep({
    super.key,
    required this.category,
    required this.descriptionController,
    required this.isAnonymous,
    required this.onAnonymousChanged,
    required this.isLoading,
    this.loadingLabel = '',
    required this.onBack,
    required this.onSubmit,
    this.anonymityKey,
  });

  final _IncidentCategory category;
  final TextEditingController descriptionController;
  final bool isAnonymous;
  final ValueChanged<bool> onAnonymousChanged;
  final bool isLoading;
  final String loadingLabel;
  final VoidCallback onBack;
  final VoidCallback onSubmit;
  final Key? anonymityKey;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BackButton(onTap: isLoading ? null : onBack),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white24
                        : Colors.black12,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color:
                            (Theme.of(context).iconTheme.color ??
                                    Theme.of(context).colorScheme.onSurface)
                                .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        category.icon,
                        color: category.iconColor,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TYPE',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                        Text(
                          category.label,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Text(
              'Description',
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 6),
            Text(
              '(optional)',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: TextField(
            controller: descriptionController,
            maxLines: 4,
            maxLength: 500,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              hintText:
                  'Briefly describe what happened. Avoid including your '
                  'own identifying details.',
              hintStyle: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 14,
                height: 1.4,
              ),
              counterStyle: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
              contentPadding: const EdgeInsets.all(14),
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Column(
          key: anonymityKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Submit Anonymously'),
              subtitle: const Text(
                'Your identity will not be sent to campus security.',
              ),
              value: isAnonymous,
              onChanged: onAnonymousChanged,
              activeThumbColor: Theme.of(context).colorScheme.primary,
              activeTrackColor: Theme.of(context).colorScheme.primary
                  .withValues(alpha: 0.45),
            ),
            const SizedBox(height: 24),
            _PrimaryActionButton(
              label: 'Submit Report',
              enabled: true,
              isLoading: isLoading,
              loadingLabel: loadingLabel,
              color: isDark ? Colors.white : const Color(0xFF2D3748),
              foregroundColor: isDark ? const Color(0xFF2D3748) : Colors.white,
              onPressed: onSubmit,
            ),
          ],
        ),
      ],
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Icon(Icons.chevron_left_rounded, color: colorScheme.onSurface),
        ),
      ),
    );
  }
}

/// Step 3: confirmation screen shown once the report has been submitted.
class _SuccessStep extends StatelessWidget {
  const _SuccessStep({
    super.key,
    required this.referenceId,
    required this.onSubmitAnother,
  });

  final String referenceId;
  final VoidCallback onSubmitAnother;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Center(
          child: Container(
            width: 120,
            height: 120,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A).withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color: Color(0xFF16A34A),
              size: 60,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Report Submitted',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Your anonymous report has been received. Campus security '
          'will review it shortly.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 28),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Column(
            children: [
              Text(
                'REFERENCE ID',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                referenceId,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Save this to follow up with campus security',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        _PrimaryActionButton(
          label: 'Submit Another Report',
          enabled: true,
          color: kTitanium,
          onPressed: onSubmitAnother,
        ),
      ],
    );
  }
}
