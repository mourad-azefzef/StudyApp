
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class SoundscapesScreen extends StatefulWidget {
  const SoundscapesScreen({super.key});

  @override
  State<SoundscapesScreen> createState() => _SoundscapesScreenState();
}

class _SoundscapesScreenState extends State<SoundscapesScreen> {
  final AudioPlayer _player = AudioPlayer();

  String? _currentSound;
  bool _loading = false;
  double _volume = 0.7;

  final List<Map<String, dynamic>> _sounds = [
    {
      'name': 'Lo-Fi',
      'file': 'assets/audio/lofi.mp3',
      'icon': Icons.headphones,
      'description': 'Musique douce pour se concentrer',
    },
    {
      'name': 'Bruit blanc',
      'file': 'assets/audio/white_noise.mp3',
      'icon': Icons.graphic_eq,
      'description': 'Un son régulier pour rester concentré',
    },
    {
      'name': 'Pluie',
      'file': 'assets/audio/rain.mp3',
      'icon': Icons.water_drop,
      'description': 'Le bruit apaisant de la pluie',
    },
    {
      'name': 'Forêt',
      'file': 'assets/audio/forest.mp3',
      'icon': Icons.forest,
      'description': 'Les sons naturels de la forêt',
    },
    {
      'name': 'Cheminée',
      'file': 'assets/audio/fireplace.mp3',
      'icon': Icons.local_fire_department,
      'description': 'Le crépitement chaleureux du feu',
    },
  ];

  Future<void> _toggleSound(Map<String, dynamic> sound) async {
    if (_loading) return;

    final file = sound['file'] as String;

    try {
      if (_currentSound == file && _player.playing) {
        await _player.pause();
        return;
      }

      setState(() => _loading = true);

      if (_currentSound != file) {
        await _player.stop();
        await _player.setAsset(file);
        await _player.setLoopMode(LoopMode.one);

        if (!mounted) return;
        setState(() => _currentSound = file);
      }

      await _player.setVolume(_volume);

      if (!mounted) return;
      setState(() => _loading = false);

      await _player.play();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _currentSound = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Impossible de lire ce son : $e'),
        ),
      );
    }
  }

  Future<void> _stopSound() async {
    await _player.stop();

    if (!mounted) return;

    setState(() {
      _currentSound = null;
    });
  }

  Future<void> _changeVolume(double value) async {
    setState(() => _volume = value);
    await _player.setVolume(value);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ambiances sonores'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(Icons.spa, size: 55, color: primary),
                  const SizedBox(height: 12),
                  const Text(
                    'Crée ton ambiance',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Choisis un son pour accompagner tes sessions '
                        'de concentration.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Choisir une ambiance',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),

          ..._sounds.map((sound) {
            final file = sound['file'] as String;
            final selected = _currentSound == file;

            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: primary.withValues(alpha: 0.12),
                  child: Icon(
                    sound['icon'] as IconData,
                    color: primary,
                  ),
                ),
                title: Text(
                  sound['name'] as String,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(sound['description'] as String),
                trailing: StreamBuilder<PlayerState>(
                  stream: _player.playerStateStream,
                  builder: (context, snapshot) {
                    final isPlaying =
                        selected && (snapshot.data?.playing ?? false);

                    return IconButton(
                      tooltip: isPlaying ? 'Pause' : 'Écouter',
                      icon: Icon(
                        isPlaying
                            ? Icons.pause_circle
                            : Icons.play_circle,
                        size: 38,
                        color: primary,
                      ),
                      onPressed: _loading
                          ? null
                          : () => _toggleSound(sound),
                    );
                  },
                ),
              ),
            );
          }),

          const SizedBox(height: 20),
          const Text(
            'Volume',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Row(
            children: [
              const Icon(Icons.volume_down),
              Expanded(
                child: Slider(
                  value: _volume,
                  onChanged: _changeVolume,
                ),
              ),
              const Icon(Icons.volume_up),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _currentSound == null || _loading
                ? null
                : _stopSound,
            icon: const Icon(Icons.stop),
            label: const Text('Arrêter le son'),
          ),
        ],
      ),
    );
  }
}
