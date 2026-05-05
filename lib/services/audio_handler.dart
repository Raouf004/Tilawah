import 'package:just_audio/just_audio.dart';
import 'package:audio_session/audio_session.dart';

class AudioPlayerService {
  static final AudioPlayerService _instance = AudioPlayerService._internal();
  factory AudioPlayerService() => _instance;
  AudioPlayerService._internal() {
    _init();
  }

  final AudioPlayer player = AudioPlayer();

  Future<void> _init() async {
    // Configure audio session for background playback
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  }

  Future<void> playTrack(String url) async {
    await player.setUrl(url);
    await player.play();
  }

  Future<void> pause() => player.pause();
  Future<void> resume() => player.play();

  void setLooping(bool loop) {
    player.setLoopMode(loop ? LoopMode.one : LoopMode.off);
  }

  Stream<bool> get playingStream => player.playingStream;
  Stream<Duration> get positionStream => player.positionStream;
  Duration? get duration => player.duration;
  bool get playing => player.playing;

  void dispose() => player.dispose();
}
