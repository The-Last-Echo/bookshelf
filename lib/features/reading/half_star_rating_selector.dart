import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';

class HalfStarRatingSelector extends StatelessWidget {
  const HalfStarRatingSelector({
    required this.ratingHalfStars,
    required this.onChanged,
    this.onClear,
    super.key,
  });

  final int? ratingHalfStars;
  final ValueChanged<int> onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < 5; index++)
              SizedBox(
                width: 48,
                height: 48,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ExcludeSemantics(
                        child: Center(
                          child: _StarVisual(
                            fill:
                                ((ratingHalfStars ?? 0) - index * 2).clamp(
                                  0,
                                  2,
                                ) /
                                2,
                            color: theme.colorScheme.primary,
                            emptyColor: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              button: true,
                              label: Strings.ratingAccessibility(index * 2 + 1),
                              child: InkWell(
                                key: ValueKey('rating-half-left-$index'),
                                onTap: () => onChanged(index * 2 + 1),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Semantics(
                              button: true,
                              label: Strings.ratingAccessibility(index * 2 + 2),
                              child: InkWell(
                                key: ValueKey('rating-half-right-$index'),
                                onTap: () => onChanged(index * 2 + 2),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (onClear != null && ratingHalfStars != null)
          TextButton(
            onPressed: onClear,
            child: const Text(Strings.removeRating),
          ),
      ],
    );
  }
}

class _StarVisual extends StatelessWidget {
  const _StarVisual({
    required this.fill,
    required this.color,
    required this.emptyColor,
  });

  final double fill;
  final Color color;
  final Color emptyColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: Stack(
        children: [
          Icon(Icons.star_border, size: 40, color: emptyColor),
          ClipRect(
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: fill,
              child: Icon(Icons.star, size: 40, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
