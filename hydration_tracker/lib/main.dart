import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'platform/sound_mobile.dart' if (dart.library.html) 'platform/sound_web.dart';
import 'dart:math';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  runApp(const HydrationApp());
}

class HydrationApp extends StatelessWidget {
  const HydrationApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HydraTrack',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2196F3),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const HomePage(),
    );
  }
}

// ─────────────────────────────────────────────
// HOME PAGE
// ─────────────────────────────────────────────
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  int _currentWater = 0;       // ml consumed today
  int _dailyGoal = 2000;       // ml goal
  List<WaterEntry> _entries = [];
  int _selectedAmount = 250;   // ml per quick-add button

  late AnimationController _waveController;
  late Animation<double> _waveAnimation;

  final List<int> _quickAmounts = [150, 250, 350, 500];

  late Box _settingsBox;
  late Box _entriesBox;
  late Box _historyBox;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _waveAnimation =
        Tween<double>(begin: 0, end: 2 * pi).animate(_waveController);
    _initHive();
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  // ── Hive Persistence ──────────────────────────
  Future<void> _initHive() async {
    _settingsBox = await Hive.openBox('settings');
    _entriesBox = await Hive.openBox('entries');
    _historyBox = await Hive.openBox('history');
    _loadData();
  }

  Future<void> _loadData() async {
    final today = _todayKey();
    final savedDay = _settingsBox.get('last_day', defaultValue: '');

    if (savedDay != today) {
      // New day – reset
      await _settingsBox.put('last_day', today);
      await _settingsBox.put('current_water', 0);
      await _entriesBox.clear();
    }

    setState(() {
      _currentWater = _settingsBox.get('current_water', defaultValue: 0);
      _dailyGoal = _settingsBox.get('daily_goal', defaultValue: 2000);
      final rawEntries = _entriesBox.values.toList();
      _entries = rawEntries
          .map((e) => WaterEntry.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    });
  }

  Future<void> _saveData() async {
    await _settingsBox.put('current_water', _currentWater);
    await _settingsBox.put('daily_goal', _dailyGoal);
    await _entriesBox.clear();
    for (final entry in _entries) {
      await _entriesBox.add(entry.toMap());
    }
  }

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  // ── Actions ──────────────────────────────────
  void _addWater(int ml) {
    setState(() {
      _currentWater = min(_currentWater + ml, _dailyGoal * 2);
      _entries.insert(0, WaterEntry(amount: ml, time: DateTime.now()));
      if (_currentWater >= _dailyGoal) {
        // Save goal completion to history
        _historyBox.add({
          'date': _todayKey(),
          'goal': _dailyGoal,
          'completedAt': DateTime.now().millisecondsSinceEpoch,
        });
        _currentWater = 0;
        _entries = [];
      }
    });
    _saveData();
    playWaterDropSound();
  }

  void _removeLastEntry() {
    if (_entries.isEmpty) return;
    setState(() {
      _currentWater = max(0, _currentWater - _entries.first.amount);
      _entries.removeAt(0);
    });
    _saveData();
  }

  void _showGoalDialog() {
    final controller =
        TextEditingController(text: _dailyGoal.toString());
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Meta diaria'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Mililitros (ml)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final val = int.tryParse(controller.text);
              if (val != null && val > 0) {
                setState(() => _dailyGoal = val);
                _saveData();
              }
              Navigator.pop(context);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  // ── UI ───────────────────────────────────────
  double get _progress => (_currentWater / _dailyGoal).clamp(0.0, 1.0);

  String get _progressText {
    if (_progress >= 1.0) return '¡Meta alcanzada! 🎉';
    final remaining = _dailyGoal - _currentWater;
    return 'Faltan $remaining ml';
  }

  int get _totalCompletions => _historyBox.length;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.water_drop, color: Colors.lightBlueAccent),
            SizedBox(width: 8),
            Text('HydraTrack',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          if (_totalCompletions > 0)
            Center(
              child: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => GoalHistoryPage(historyBox: _historyBox),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    '$_totalCompletions 🏆',
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 14),
                  ),
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _showGoalDialog,
            tooltip: 'Cambiar meta diaria',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildProgressCard(),
            const SizedBox(height: 16),
            _buildQuickAddCard(),
            const SizedBox(height: 16),
            _buildHistoryCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1565C0), Color(0xFF42A5F5)],
          ),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text('Consumo de Hoy',
                style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    letterSpacing: 1.2)),
            const SizedBox(height: 16),
            _buildWaterGlass(),
            const SizedBox(height: 16),
            Text(
              '$_currentWater / $_dailyGoal ml',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              _progressText,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: _progress,
                minHeight: 10,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation(Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWaterGlass() {
    return AnimatedBuilder(
      animation: _waveAnimation,
      builder: (_, __) {
        return CustomPaint(
          size: const Size(120, 140),
          painter: WaterGlassPainter(
            progress: _progress,
            wavePhase: _waveAnimation.value,
          ),
        );
      },
    );
  }

  Widget _buildQuickAddCard() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Agregar agua',
                style:
                    TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: _quickAmounts
                  .map((ml) => _QuickAddButton(
                        ml: ml,
                        selected: ml == _selectedAmount,
                        onTap: () => setState(() => _selectedAmount = ml),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1565C0),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.add, color: Colors.white),
                label: Text(
                  'Agregar $_selectedAmount ml',
                  style: const TextStyle(
                      fontSize: 16,
                      color: Colors.white,
                      fontWeight: FontWeight.bold),
                ),
                onPressed: () => _addWater(_selectedAmount),
              ),
            ),
            if (_entries.isNotEmpty) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _removeLastEntry,
                icon: const Icon(Icons.undo, size: 16),
                label: const Text('Deshacer último'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryCard() {
    if (_entries.isEmpty) {
      return Card(
        elevation: 2,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.water_drop_outlined,
                    size: 40, color: Colors.grey),
                SizedBox(height: 8),
                Text('Aún no has registrado agua hoy.',
                    style: TextStyle(color: Colors.grey)),
                Text('¡Empieza a hidratarte!',
                    style: TextStyle(color: Colors.grey)),
              ],
            ),
          ),
        ),
      );
    }

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Historial de hoy',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
                Text('${_entries.length} registros',
                    style: TextStyle(
                        color: Colors.grey.shade600, fontSize: 12)),
              ],
            ),
            const Divider(),
            ...(_entries.take(10).map((e) => _EntryTile(entry: e))),
            if (_entries.length > 10)
              Center(
                child: Text(
                  '+ ${_entries.length - 10} más',
                  style: TextStyle(color: Colors.grey.shade500),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// WATER GLASS PAINTER
// ─────────────────────────────────────────────
class WaterGlassPainter extends CustomPainter {
  final double progress;
  final double wavePhase;

  WaterGlassPainter({required this.progress, required this.wavePhase});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Glass outline
    final glassPaint = Paint()
      ..color = Color.fromRGBO(255, 255, 255, 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    final glassPath = Path()
      ..moveTo(w * 0.15, 0)
      ..lineTo(w * 0.05, h)
      ..lineTo(w * 0.95, h)
      ..lineTo(w * 0.85, 0)
      ..close();

    // Water fill
    if (progress > 0) {
      final waterLevel = h * (1 - progress * 0.9);
      final waterPaint = Paint()
        ..color = const Color.fromRGBO(66, 165, 245, 0.7);

      final waterPath = Path();
      waterPath.moveTo(w * 0.05 + (w * 0.9) * (1 - progress) * 0.1, h);
      waterPath.lineTo(w * 0.95 - (w * 0.9) * (1 - progress) * 0.1, h);

      // Right side up
      waterPath.lineTo(
          w * 0.85 - (w * 0.7) * (1 - progress * 0.9), waterLevel);

      // Wave top
      for (double x = w * 0.85 - (w * 0.7) * (1 - progress * 0.9);
          x >= w * 0.15 + (w * 0.7) * (1 - progress * 0.9);
          x -= 2) {
        final normalizedX =
            (x - w * 0.15) / (w * 0.7) * 2 * pi * 2;
        final waveY = sin(normalizedX + wavePhase) * 4 * progress;
        waterPath.lineTo(x, waterLevel + waveY);
      }

      waterPath.lineTo(
          w * 0.15 + (w * 0.7) * (1 - progress * 0.9), waterLevel);
      waterPath.close();

      canvas.clipPath(glassPath);
      canvas.drawPath(waterPath, waterPaint);
    }

    canvas.drawPath(glassPath, glassPaint);

    // Percentage text
    final textPainter = TextPainter(
      text: TextSpan(
        text: '${(progress * 100).toInt()}%',
        style: TextStyle(
          color: progress > 0.5 ? Colors.white : Colors.white70,
          fontSize: 22,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
        canvas,
        Offset((w - textPainter.width) / 2,
            (h - textPainter.height) / 2));
  }

  @override
  bool shouldRepaint(WaterGlassPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.wavePhase != wavePhase;
}

// ─────────────────────────────────────────────
// QUICK ADD BUTTON
// ─────────────────────────────────────────────
class _QuickAddButton extends StatelessWidget {
  final int ml;
  final bool selected;
  final VoidCallback onTap;

  const _QuickAddButton(
      {required this.ml, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF1565C0)
              : Colors.blue.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? const Color(0xFF1565C0)
                : Colors.blue.shade200,
            width: 2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.water_drop,
                color: selected ? Colors.white : Colors.blue.shade400,
                size: 20),
            const SizedBox(height: 4),
            Text(
              '$ml ml',
              style: TextStyle(
                color: selected ? Colors.white : Colors.blue.shade700,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// ENTRY TILE
// ─────────────────────────────────────────────
class _EntryTile extends StatelessWidget {
  final WaterEntry entry;
  const _EntryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final time =
        '${entry.time.hour.toString().padLeft(2, '0')}:${entry.time.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child:
                Icon(Icons.water_drop, color: Colors.blue.shade400, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${entry.amount} ml',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Text(
            time,
            style:
                TextStyle(color: Colors.grey.shade500, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// MODEL
// ─────────────────────────────────────────────
class WaterEntry {
  final int amount;
  final DateTime time;

  WaterEntry({required this.amount, required this.time});

  Map<String, dynamic> toMap() => {
        'amount': amount,
        'time': time.millisecondsSinceEpoch,
      };

  factory WaterEntry.fromMap(Map<String, dynamic> map) => WaterEntry(
        amount: map['amount'] as int,
        time: DateTime.fromMillisecondsSinceEpoch(map['time'] as int),
      );
}

// ─────────────────────────────────────────────
// GOAL HISTORY PAGE
// ─────────────────────────────────────────────
class GoalHistoryPage extends StatelessWidget {
  final Box historyBox;
  const GoalHistoryPage({super.key, required this.historyBox});

  @override
  Widget build(BuildContext context) {
    final completions = historyBox.values.toList().reversed.toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        title: const Text('Metas completadas'),
      ),
      body: completions.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.emoji_events_outlined,
                      size: 60, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('Aún no completaste ninguna meta.',
                      style: TextStyle(color: Colors.grey, fontSize: 16)),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: completions.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final c = Map<String, dynamic>.from(completions[index]);
                final date = DateTime.fromMillisecondsSinceEpoch(
                    c['completedAt'] as int);
                final goal = c['goal'] as int;
                final day = c['date'] as String;
                final timeStr =
                    '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.blue.shade50,
                    child: const Icon(Icons.emoji_events,
                        color: Color(0xFF1565C0)),
                  ),
                  title: Text('Meta: $goal ml'),
                  subtitle: Text('$day  -  $timeStr'),
                );
              },
            ),
    );
  }
}
