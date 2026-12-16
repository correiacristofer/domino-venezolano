import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/game_provider.dart';
import '../widgets/theme_toggle_button.dart';
import 'turn_order_screen.dart';

class TeamSetupScreen extends StatefulWidget {
  const TeamSetupScreen({super.key});

  @override
  State<TeamSetupScreen> createState() => _TeamSetupScreenState();
}

class _TeamSetupScreenState extends State<TeamSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _team1Controller = TextEditingController();
  final _team2Controller = TextEditingController();
  final _team1Player1Controller = TextEditingController();
  final _team1Player2Controller = TextEditingController();
  final _team2Player1Controller = TextEditingController();
  final _team2Player2Controller = TextEditingController();
  late final String _randomPhrase;

  @override
  void initState() {
    super.initState();
    // Picked once so the phrase does not change on every rebuild.
    _randomPhrase = context.read<GameProvider>().getRandomPhrase();
    _loadLastTeamNames();
  }

  Future<void> _loadLastTeamNames() async {
    final provider = Provider.of<GameProvider>(context, listen: false);
    final lastNames = await provider.getLastTeamNames();
    if (!mounted) return;
    if (lastNames['team1']!.isNotEmpty) {
      _team1Controller.text = lastNames['team1']!;
    }
    if (lastNames['team2']!.isNotEmpty) {
      _team2Controller.text = lastNames['team2']!;
    }
    if (lastNames['team1Player1']!.isNotEmpty) {
      _team1Player1Controller.text = lastNames['team1Player1']!;
    }
    if (lastNames['team1Player2']!.isNotEmpty) {
      _team1Player2Controller.text = lastNames['team1Player2']!;
    }
    if (lastNames['team2Player1']!.isNotEmpty) {
      _team2Player1Controller.text = lastNames['team2Player1']!;
    }
    if (lastNames['team2Player2']!.isNotEmpty) {
      _team2Player2Controller.text = lastNames['team2Player2']!;
    }
  }

  @override
  void dispose() {
    _team1Controller.dispose();
    _team2Controller.dispose();
    _team1Player1Controller.dispose();
    _team1Player2Controller.dispose();
    _team2Player1Controller.dispose();
    _team2Player2Controller.dispose();
    super.dispose();
  }

  /// Players in the order their fields appear, so a repeated name is flagged
  /// on the second one.
  List<TextEditingController> get _playerControllers => [
        _team1Player1Controller,
        _team1Player2Controller,
        _team2Player1Controller,
        _team2Player2Controller,
      ];

  /// A name as people read it: case, accents and extra spaces do not count,
  /// so "José" and " jose " are the same person at the table.
  static String _sameNameKey(String name) {
    const accents = {
      'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a',
      'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
      'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
      'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o',
      'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
    };
    final lower = name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return lower.split('').map((c) => accents[c] ?? c).join();
  }

  /// Two players with the same name would make "Sale José" useless.
  String? _validatePlayer(String? value, int index) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Nombre requerido';
    final key = _sameNameKey(name);
    final repeated = _playerControllers
        .take(index)
        .any((controller) => _sameNameKey(controller.text) == key);
    return repeated ? '$name ya está en la mesa. Ponle un apodo.' : null;
  }

  void _continueToTurnOrder() {
    if (_formKey.currentState!.validate()) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TurnOrderScreen(
            team1Name: _team1Controller.text.trim(),
            team2Name: _team2Controller.text.trim(),
            team1Player1: _team1Player1Controller.text.trim(),
            team1Player2: _team1Player2Controller.text.trim(),
            team2Player1: _team2Player1Controller.text.trim(),
            team2Player2: _team2Player2Controller.text.trim(),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: ThemeToggleButton(color: colors.onSurfaceVariant),
                ),
                
                // App Title
                Icon(
                  Icons.casino,
                  size: 80,
                  color: colors.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  'DOMINO VENEZOLANO',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                
                const SizedBox(height: 8),
                
                // Venezuelan phrase
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.outlineVariant, width: 1),
                  ),
                  child: Text(
                    _randomPhrase,
                    style: TextStyle(
                      color: colors.primary,
                      fontSize: 18,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                
                const SizedBox(height: 40),
                
                // TEAM 1
                Text(
                  'EQUIPO 1',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
                _buildTextField(
                  controller: _team1Controller,
                  hint: 'Nombre del equipo 1',
                  validator: (value) => value == null || value.trim().isEmpty 
                      ? 'Ingresa el nombre del equipo 1' 
                      : null,
                ),
                
                const SizedBox(height: 12),
                Row(
                  // Top-aligned: a warning under one field must not move the other.
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildTextField(
                        controller: _team1Player1Controller,
                        hint: 'Jugador 1',
                        validator: (value) => _validatePlayer(value, 0),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildTextField(
                        controller: _team1Player2Controller,
                        hint: 'Jugador 2',
                        validator: (value) => _validatePlayer(value, 1),
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 32),
                
                // TEAM 2
                Text(
                  'EQUIPO 2',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
                _buildTextField(
                  controller: _team2Controller,
                  hint: 'Nombre del equipo 2',
                  validator: (value) {
                    final name = value?.trim() ?? '';
                    if (name.isEmpty) return 'Ingresa el nombre del equipo 2';
                    // Two equal teams would make the scoreboard unreadable.
                    return _sameNameKey(name) ==
                            _sameNameKey(_team1Controller.text)
                        ? 'Los dos equipos se llaman igual. Cambia uno.'
                        : null;
                  },
                ),
                
                const SizedBox(height: 12),
                Row(
                  // Top-aligned: a warning under one field must not move the other.
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildTextField(
                        controller: _team2Player1Controller,
                        hint: 'Jugador 1',
                        validator: (value) => _validatePlayer(value, 2),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildTextField(
                        controller: _team2Player2Controller,
                        hint: 'Jugador 2',
                        validator: (value) => _validatePlayer(value, 3),
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 50),
                
                // Continue Button
                ElevatedButton(
                  onPressed: _continueToTurnOrder,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 4,
                  ),
                  child: const Text(
                    'CONTINUAR →',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                
                const SizedBox(height: 20),
                
                // Rules
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.tertiaryContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.tertiary.withValues(alpha: 0.45), width: 1),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.emoji_events,
                        color: colors.onTertiaryContainer,
                        size: 28,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'El primer equipo que llegue a 100 puntos GANA',
                        style: TextStyle(
                          color: colors.onTertiaryContainer,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Solo se cuentan las fichas del equipo PERDEDOR 🐷',
                        style: TextStyle(
                          color: colors.onTertiaryContainer,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    String? Function(String?)? validator,
  }) {
    final colors = Theme.of(context).colorScheme;
    return TextFormField(
      controller: controller,
      style: TextStyle(color: colors.onSurface, fontSize: 18),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: colors.onSurfaceVariant, fontSize: 16),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        // The repeated-name message needs room in the half-width fields.
        errorMaxLines: 4,
      ),
      validator: validator,
    );
  }
}
