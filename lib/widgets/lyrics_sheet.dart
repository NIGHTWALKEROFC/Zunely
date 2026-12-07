import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/saavn_api.dart';

void showLyricsSheet(BuildContext context, Track track) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, controller) {
        final cs = Theme.of(context).colorScheme;
        return FutureBuilder<String>(
          future: SaavnApi.lyrics(track.id.substring(6)),
          builder: (_, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final text = s.data ?? '';
            return ListView(controller: controller, padding: const EdgeInsets.fromLTRB(24, 0, 24, 40), children: [
              Text(track.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
              const SizedBox(height: 2),
              Text(track.artist, style: TextStyle(color: cs.onSurfaceVariant)),
              const SizedBox(height: 22),
              Text(
                text.isEmpty ? 'Lyrics are not available for this song.' : text,
                style: TextStyle(
                  fontSize: text.isEmpty ? 15 : 19,
                  height: 1.65,
                  fontWeight: text.isEmpty ? FontWeight.w500 : FontWeight.w700,
                  color: text.isEmpty ? cs.onSurfaceVariant : null,
                ),
              ),
            ]);
          },
        );
      },
    ),
  );
}
