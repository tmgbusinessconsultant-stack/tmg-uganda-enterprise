import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class TmgLoadingState extends StatelessWidget {
  const TmgLoadingState({
    super.key,
    required this.semanticsLabel,
    this.rows = 3,
  });

  final String semanticsLabel;
  final int rows;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Semantics(
      container: true,
      liveRegion: true,
      label: semanticsLabel,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.all(TmgSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List<Widget>.generate(rows, (index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: TmgSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: TmgControlTokens.controlHeightSm,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(TmgRadius.sm),
                      ),
                    ),
                    const SizedBox(height: TmgSpacing.xs),
                    Container(
                      height: TmgSpacing.sm,
                      width: index.isEven ? 180 : 240,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(TmgRadius.pill),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class TmgEmptyState extends StatelessWidget {
  const TmgEmptyState({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(TmgSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 40,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: TmgSpacing.md),
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge,
                ),
              ),
              if (message != null) ...[
                const SizedBox(height: TmgSpacing.xs),
                Text(message!, textAlign: TextAlign.center),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: TmgSpacing.md),
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class TmgErrorState extends StatelessWidget {
  const TmgErrorState({
    super.key,
    required this.title,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String title;
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      child: TmgEmptyState(
        icon: Icons.error_outline,
        title: title,
        message: message,
        actionLabel: retryLabel,
        onAction: onRetry,
      ),
    );
  }
}

class TmgOfflineBanner extends StatelessWidget {
  const TmgOfflineBanner({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      liveRegion: true,
      label: message,
      child: Material(
        color: colors.errorContainer,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            TmgSpacing.md,
            TmgSpacing.xs,
            TmgSpacing.xs,
            TmgSpacing.xs,
          ),
          child: Row(
            children: [
              Icon(Icons.cloud_off_outlined, color: colors.onErrorContainer),
              const SizedBox(width: TmgSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(color: colors.onErrorContainer),
                ),
              ),
              if (actionLabel != null && onAction != null)
                TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ),
        ),
      ),
    );
  }
}

class TmgPermissionDeniedState extends StatelessWidget {
  const TmgPermissionDeniedState({
    super.key,
    required this.title,
    required this.message,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: TmgEmptyState(
        icon: Icons.lock_outline,
        title: title,
        message: message,
      ),
    );
  }
}
