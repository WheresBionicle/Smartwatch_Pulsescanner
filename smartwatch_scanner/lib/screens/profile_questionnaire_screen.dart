import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/api_service.dart';
import '../services/pulse_monitoring_service.dart';
import '../widgets/adaptive_app_bar_title.dart';
import 'auth_screen.dart';

class ProfileQuestionnaireScreen extends StatefulWidget {
  const ProfileQuestionnaireScreen({super.key});

  @override
  State<ProfileQuestionnaireScreen> createState() =>
      _ProfileQuestionnaireScreenState();
}

class _ProfileQuestionnaireScreenState
    extends State<ProfileQuestionnaireScreen> {
  final PulseMonitoringService _service = PulseMonitoringService.instance;

  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();

  String _gender = 'Мужской';
  bool _smokes = false;
  bool _alcohol = false;
  bool _lowActivity = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    await _service.initialize();
    final profile = _service.profile;

    if (profile != null) {
      _gender = profile.gender;
      _ageController.text = profile.age.toString();
      _heightController.text = profile.heightCm.toStringAsFixed(0);
      _weightController.text = profile.weightKg.toStringAsFixed(1);
      _smokes = profile.smokes;
      _alcohol = profile.alcohol;
      _lowActivity = profile.lowActivity;
    }

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _saveProfile() async {
    final age = int.tryParse(_ageController.text.trim());
    final height = double.tryParse(_heightController.text.trim());
    final weight = double.tryParse(_weightController.text.trim());

    if (age == null || height == null || weight == null) {
      _showSnackBar('Проверьте корректность анкеты (возраст/рост/вес).');
      return;
    }

    final profile = UserProfile(
      gender: _gender,
      age: age,
      heightCm: height,
      weightKg: weight,
      smokes: _smokes,
      alcohol: _alcohol,
      lowActivity: _lowActivity,
    );

    await _service.saveProfile(profile);
    _showSnackBar('Анкета сохранена.');
  }

  void _showSnackBar(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openAuth() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
    if (result == true && mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final colorScheme = Theme.of(context).colorScheme;
    final isLoggedIn = ApiService.instance.isLoggedIn;

    return Scaffold(
      appBar: AppBar(title: const AdaptiveAppBarTitle('Анкета пользователя')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Account block
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Синхронизация с врачом',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  if (isLoggedIn) ...[
                    const UserIdTile(),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await ApiService.instance.logout();
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.logout, size: 18),
                      label: const Text('Выйти из аккаунта'),
                    ),
                  ] else ...[
                    Text(
                      'Войдите в аккаунт, чтобы специалист мог видеть ваши данные в реальном времени.',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _openAuth,
                        icon: const Icon(Icons.person_outline),
                        label: const Text('Войти / Зарегистрироваться'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: colorScheme.primary.withValues(alpha: 0.1),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Базовые данные пользователя',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                SizedBox(height: 6),
                Text(
                  'Эти параметры используются для интерпретации метрик пульса.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _gender,
                    decoration: const InputDecoration(labelText: 'Пол'),
                    items: const [
                      DropdownMenuItem(
                        value: 'Мужской',
                        child: Text('Мужской'),
                      ),
                      DropdownMenuItem(
                        value: 'Женский',
                        child: Text('Женский'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }
                      setState(() => _gender = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _ageController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Возраст'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _heightController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Рост (см)'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _weightController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Вес (кг)'),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    value: _smokes,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Курение'),
                    onChanged: (value) => setState(() => _smokes = value),
                  ),
                  SwitchListTile(
                    value: _alcohol,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Регулярный алкоголь'),
                    onChanged: (value) => setState(() => _alcohol = value),
                  ),
                  SwitchListTile(
                    value: _lowActivity,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Низкая физическая активность'),
                    onChanged: (value) => setState(() => _lowActivity = value),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _saveProfile,
                      icon: const Icon(Icons.save),
                      label: const Text('Сохранить анкету'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }
}
