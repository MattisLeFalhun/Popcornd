import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/network/tmdb_config.dart';
import '../../features/search/data/models/media_result.dart';

/// A poster tile for a single [MediaResult]: poster image, title, year, and a
/// small movie/TV badge. Used by the search results grid today; intended to
/// be reused by the Movies/TV Shows tabs once they list real content.
class MediaPosterCard extends StatelessWidget {
  const MediaPosterCard({
    required this.result,
    this.onTap,
    this.bottomOverlay,
    super.key,
  });

  final MediaResult result;
  final VoidCallback? onTap;

  /// Optional widget displayed between the poster image and the title area.
  /// Used for progress bars on TV shows.
  final Widget? bottomOverlay;

  @override
  Widget build(BuildContext context) {
    final posterUrl = TmdbConfig.posterUrl(result.posterPath);

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (posterUrl != null)
                    CachedNetworkImage(
                      imageUrl: posterUrl,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => const ColoredBox(
                        color: Colors.black26,
                      ),
                      errorWidget: (context, url, error) => const _PosterFallback(),
                    )
                  else
                    const _PosterFallback(),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: _MediaTypeBadge(mediaType: result.mediaType),
                  ),
                ],
              ),
            ),
            if (bottomOverlay != null) bottomOverlay!,
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  if (result.year != null)
                    Text(
                      '${result.year}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PosterFallback extends StatelessWidget {
  const _PosterFallback();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Colors.black26,
      child: Center(
        child: Icon(Icons.image_not_supported_outlined, color: Colors.white38),
      ),
    );
  }
}

class _MediaTypeBadge extends StatelessWidget {
  const _MediaTypeBadge({required this.mediaType});

  final MediaType mediaType;

  @override
  Widget build(BuildContext context) {
    final isMovie = mediaType == MediaType.movie;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        isMovie ? 'MOVIE' : 'TV',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
