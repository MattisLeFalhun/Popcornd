import 'package:flutter/material.dart';

/// Progress bar for TV show watch progress.
///
/// Colors:
/// - Orange: in progress (watched < total)
/// - Green: fully watched but show still airing
/// - Purple: fully watched and show has ended
class TvProgressBar extends StatelessWidget {
  const TvProgressBar({
    required this.watchedCount,
    required this.totalCount,
    required this.isEnded,
    this.height = 4.0,
    super.key,
  });

  final int watchedCount;
  final int totalCount;
  final bool isEnded;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (totalCount <= 0) {
      return SizedBox(height: height);
    }

    final progress = (watchedCount / totalCount).clamp(0.0, 1.0);
    final isComplete = watchedCount >= totalCount;

    // Determine color based on progress and show status
    final Color barColor;
    if (!isComplete) {
      barColor = Colors.orange;
    } else if (isEnded) {
      barColor = Colors.purple;
    } else {
      barColor = Colors.green;
    }

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey.shade800,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: progress,
        child: Container(
          decoration: BoxDecoration(
            color: barColor,
            borderRadius: BorderRadius.circular(height / 2),
          ),
        ),
      ),
    );
  }
}
