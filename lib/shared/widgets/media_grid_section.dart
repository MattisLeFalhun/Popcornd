import 'package:flutter/material.dart';

/// A titled section of posters, as a sliver: a colored header with the number
/// of items, then a grid that scrolls with the page.
///
/// Items are built lazily, so that large libraries stay fast.
class MediaGridSection extends StatelessWidget {
  const MediaGridSection({
    required this.title,
    required this.color,
    required this.itemCount,
    required this.itemBuilder,
    super.key,
  });

  final String title;
  final Color color;
  final int itemCount;
  final NullableIndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium;

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 20,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: titleStyle?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                Text(
                  '$itemCount',
                  style: titleStyle?.copyWith(color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          sliver: SliverGrid.builder(
            itemCount: itemCount,
            // Gives 3 columns on phones, more on wider screens.
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 136,
              childAspectRatio: 0.55,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemBuilder: itemBuilder,
          ),
        ),
      ],
    );
  }
}
