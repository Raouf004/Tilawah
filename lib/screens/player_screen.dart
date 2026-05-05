import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/track.dart';
import '../services/audio_handler.dart';
import '../services/playlist_service.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with WidgetsBindingObserver {
  final _audio = AudioPlayerService();
  final _playlist = PlaylistService();
  Map<String, List<Track>>? _categories;
  Track? _currentTrack;
  DateTime? _sessionStart;
  bool _isLooping = false;
  int _elapsedSeconds = 0;
  Timer? _displayTimer;
  bool _isLoadingTrack = false;
  String? _expandedCategory;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _playlist.fetchPlaylist().then((c) {
      if (mounted) setState(() => _categories = c);
    });
    _displayTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_sessionStart != null && mounted) {
        setState(() {
          _elapsedSeconds = DateTime.now().difference(_sessionStart!).inSeconds;
        });
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _forceSave();
  }

  @override
  void dispose() {
    _displayTimer?.cancel();
    _forceSave();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _forceSave() async {
    if (_currentTrack == null || _sessionStart == null) return;
    final secs = DateTime.now().difference(_sessionStart!).inSeconds;
    if (secs < 3) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('listening_sessions')
          .doc(uid)
          .collection('sessions')
          .add({
            'trackId': _currentTrack!.id,
            'trackTitle': _currentTrack!.title,
            'category': _currentTrack!.category,
            'durationSeconds': secs,
            'date': DateTime.now().toIso8601String(),
          });
      setState(() {
        _sessionStart = DateTime.now();
        _elapsedSeconds = 0;
      });
    } catch (e) {
      debugPrint('Save error: $e');
    }
  }

  Future<void> _playTrack(Track track) async {
    await _forceSave();
    setState(() {
      _currentTrack = track;
      _sessionStart = DateTime.now();
      _elapsedSeconds = 0;
      _isLoadingTrack = true;
    });
    await _audio.playTrack(track.audioUrl);
    if (mounted) setState(() => _isLoadingTrack = false);
  }

  Future<void> _toggleFavourite(Track track) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final ref = FirebaseFirestore.instance
        .collection('favourites')
        .doc(uid)
        .collection('tracks')
        .doc(track.id);
    final doc = await ref.get();
    if (doc.exists) {
      await ref.delete();
    } else {
      await ref.set({
        'trackId': track.id,
        'title': track.title,
        'category': track.category,
        'addedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_categories == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.deepPurple.shade300),
            const SizedBox(height: 16),
            Text(
              'Loading playlist...',
              style: TextStyle(color: Colors.grey.shade500),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Mini player at top
        if (_currentTrack != null) _buildNowPlaying(isDark),

        // Playlist
        Expanded(
          child: _categories!.isEmpty
              ? const Center(child: Text('No tracks available'))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: _categories!.length,
                  itemBuilder: (ctx, i) {
                    final entry = _categories!.entries.elementAt(i);
                    return _buildCategoryTile(entry.key, entry.value, isDark);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildNowPlaying(bool isDark) {
    return StreamBuilder<bool>(
      stream: _audio.playingStream,
      builder: (context, snap) {
        final playing = snap.data ?? false;

        return Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [const Color(0xFF2D1B69), const Color(0xFF1A1040)]
                  : [Colors.deepPurple.shade400, Colors.deepPurple.shade700],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.deepPurple.withOpacity(0.4),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              // Track info row
              Row(
                children: [
                  // Album art placeholder
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _isLoadingTrack
                        ? const Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            ),
                          )
                        : const Icon(
                            Icons.music_note,
                            color: Colors.white,
                            size: 28,
                          ),
                  ),
                  const SizedBox(width: 12),
                  // Track name and category
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _currentTrack!.title,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _currentTrack!.category,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.7),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Elapsed: ${_formatDuration(_elapsedSeconds)}',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.5),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Favourite button
                  StreamBuilder<DocumentSnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('favourites')
                        .doc(FirebaseAuth.instance.currentUser!.uid)
                        .collection('tracks')
                        .doc(_currentTrack!.id)
                        .snapshots(),
                    builder: (ctx, snap) {
                      final isFav = snap.data?.exists == true;
                      return IconButton(
                        icon: Icon(
                          isFav ? Icons.favorite : Icons.favorite_border,
                          color: isFav ? Colors.red.shade300 : Colors.white70,
                          size: 22,
                        ),
                        onPressed: () => _toggleFavourite(_currentTrack!),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Controls row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Loop button
                  IconButton(
                    icon: Icon(
                      _isLooping ? Icons.repeat_one : Icons.repeat,
                      color: _isLooping ? Colors.white : Colors.white54,
                      size: 22,
                    ),
                    onPressed: () {
                      setState(() => _isLooping = !_isLooping);
                      _audio.setLooping(_isLooping);
                    },
                  ),

                  // Play/Pause button
                  GestureDetector(
                    onTap: () => playing ? _audio.pause() : _audio.resume(),
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        playing ? Icons.pause : Icons.play_arrow,
                        color: Colors.deepPurple.shade700,
                        size: 32,
                      ),
                    ),
                  ),

                  // Save session button
                  IconButton(
                    icon: const Icon(
                      Icons.save_alt,
                      color: Colors.white54,
                      size: 22,
                    ),
                    onPressed: () async {
                      await _forceSave();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Row(
                              children: [
                                Icon(
                                  Icons.check_circle,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                SizedBox(width: 8),
                                Text('Session saved!'),
                              ],
                            ),
                            backgroundColor: Colors.green.shade700,
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 1),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCategoryTile(String category, List<Track> tracks, bool isDark) {
    final isExpanded = _expandedCategory == category;
    final hasCurrentTrack = tracks.any((t) => t.id == _currentTrack?.id);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasCurrentTrack
              ? Colors.deepPurple.withOpacity(0.5)
              : Colors.transparent,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Category header
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              setState(() {
                _expandedCategory = isExpanded ? null : category;
              });
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.deepPurple.shade400,
                          Colors.deepPurple.shade700,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.person,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          category,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '${tracks.length} surahs',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasCurrentTrack)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Playing',
                        style: TextStyle(
                          color: Colors.deepPurple,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: Colors.grey,
                  ),
                ],
              ),
            ),
          ),

          // Track list
          if (isExpanded) ...[
            Divider(height: 1, color: Colors.grey.withOpacity(0.2)),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: tracks.length,
              itemBuilder: (ctx, i) {
                final track = tracks[i];
                final isCurrent = _currentTrack?.id == track.id;

                return InkWell(
                  onTap: () => _playTrack(track),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? Colors.deepPurple.withOpacity(0.08)
                          : null,
                    ),
                    child: Row(
                      children: [
                        // Track number or playing indicator
                        SizedBox(
                          width: 32,
                          child: isCurrent
                              ? StreamBuilder<bool>(
                                  stream: _audio.playingStream,
                                  builder: (ctx, snap) {
                                    final playing = snap.data ?? false;
                                    return Icon(
                                      playing ? Icons.equalizer : Icons.pause,
                                      color: Colors.deepPurple,
                                      size: 20,
                                    );
                                  },
                                )
                              : Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: 13,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                        ),
                        const SizedBox(width: 10),

                        // Track title
                        Expanded(
                          child: Text(
                            track.title,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isCurrent
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isCurrent ? Colors.deepPurple : null,
                            ),
                          ),
                        ),

                        // Favourite button
                        StreamBuilder<DocumentSnapshot>(
                          stream: FirebaseFirestore.instance
                              .collection('favourites')
                              .doc(FirebaseAuth.instance.currentUser!.uid)
                              .collection('tracks')
                              .doc(track.id)
                              .snapshots(),
                          builder: (ctx, snap) {
                            final isFav = snap.data?.exists == true;
                            return GestureDetector(
                              onTap: () => _toggleFavourite(track),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  isFav
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: isFav
                                      ? Colors.red
                                      : Colors.grey.shade400,
                                  size: 18,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
