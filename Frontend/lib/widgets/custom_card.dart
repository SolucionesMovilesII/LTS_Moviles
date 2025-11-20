import 'package:flutter/material.dart';

class CustomCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String description;
  final Widget icon;
  final VoidCallback? onTap;
  final Color? backgroundColor;

  /// Estado de carga
  final bool isLoading;

  /// Texto de error (si hay)
  final String? errorMessage;

  /// Acción de reintento en caso de error
  final VoidCallback? onRetry;

  /// 🔹 Widget opcional a la derecha (por ej. porcentaje)
  final Widget? trailing;

  const CustomCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    this.onTap,
    this.backgroundColor,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    this.trailing,
  });

  /// 🔹 Constructor para estado "loading"
  const CustomCard.loading({
    Key? key,
    required String title,
    required Widget icon,
  }) : this(
          key: key,
          title: title,
          subtitle: '',
          description: '',
          icon: icon,
          isLoading: true,
        );

  /// 🔹 Constructor para estado "error"
  const CustomCard.error({
    Key? key,
    required String title,
    required Widget icon,
    required String message,
    VoidCallback? onRetry,
  }) : this(
          key: key,
          title: title,
          subtitle: '',
          description: '',
          icon: icon,
          errorMessage: message,
          onRetry: onRetry,
        );

  @override
  Widget build(BuildContext context) {
    final effectiveOnTap = isLoading
        ? null
        : (errorMessage != null ? onRetry : onTap);

    return Opacity(
      opacity: isLoading ? 0.7 : 1.0,
      child: Container(
        margin: EdgeInsets.zero,
        decoration: BoxDecoration(
          color: backgroundColor ??
              (Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).colorScheme.surface
                  : Colors.white),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withValues(alpha: 0.3)
                  : Colors.black.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
              spreadRadius: 0,
            ),
            BoxShadow(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withValues(alpha: 0.15)
                  : Colors.black.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
              spreadRadius: 0,
            ),
          ],
          border: Border.all(
            color: Theme.of(context).brightness == Brightness.dark
                ? Theme.of(context)
                    .colorScheme
                    .outline
                    .withValues(alpha: 0.12)
                : Theme.of(context)
                    .colorScheme
                    .outline
                    .withValues(alpha: 0.06),
            width: 1,
          ),
        ),
        child: InkWell(
          onTap: effectiveOnTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                // Texto
                Expanded(child: _buildContent(context)),
                const SizedBox(width: 16),
                // Icono + trailing
                _buildRightSide(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (isLoading) {
      return Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Cargando…',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ],
      );
    }

    if (errorMessage != null) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline,
            color: Theme.of(context).colorScheme.error,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              errorMessage!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w500,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          description,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.6),
              ),
        ),
      ],
    );
  }

  Widget _buildRightSide(BuildContext context) {
    if (isLoading) {
      return SizedBox(
        width: 60,
        height: 60,
        child: Center(
          child: SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation<Color>(
                Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      );
    }

    if (errorMessage != null) {
      return Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context)
              .colorScheme
              .errorContainer
              .withValues(alpha: 0.2),
          border: Border.all(
            color:
                Theme.of(context).colorScheme.error.withValues(alpha: 0.4),
            width: 1,
          ),
        ),
        child: Icon(
          Icons.refresh,
          color: Theme.of(context).colorScheme.error,
        ),
      );
    }

    // Icono + trailing (por ejemplo, porcentaje)
    return SizedBox(
      width: 72,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).colorScheme.surfaceContainer
                  : Theme.of(context)
                      .colorScheme
                      .primaryContainer
                      .withValues(alpha: 0.1),
              border: Border.all(
                color: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.1),
                width: 1,
              ),
            ),
            child: icon,
          ),
          if (trailing != null) ...[
            const SizedBox(height: 6),
            DefaultTextStyle(
              style: Theme.of(context).textTheme.labelMedium ??
                  const TextStyle(fontSize: 12),
              child: trailing!,
            ),
          ],
        ],
      ),
    );
  }
}
