import 'package:flutter/material.dart';

extension ScoutLabels on BuildContext {
  String l(String english, String portuguese) =>
      Localizations.localeOf(this).languageCode == 'pt' ? portuguese : english;
  String translateMessage(String message) => switch (message) {
    'Enter a name and abbreviation.' => l(
      'Enter a name and abbreviation.',
      'Informe nome e sigla.',
    ),
    'Could not save the team.' => l(
      'Could not save the team.',
      'Não foi possível salvar o time.',
    ),
    'Enter a name and jersey number.' => l(
      'Enter a name and jersey number.',
      'Informe nome e camisa.',
    ),
    'Check whether that jersey number is already in use.' => l(
      'Check whether that jersey number is already in use.',
      'Verifique se a camisa já está em uso neste time.',
    ),
    'Player not found.' => l('Player not found.', 'Jogador não encontrado.'),
    _ => message,
  };
}

class AppLanguage extends InheritedWidget {
  const AppLanguage({super.key, required this.change, required super.child});

  final Future<void> Function(String code) change;

  static AppLanguage of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppLanguage>()!;

  @override
  bool updateShouldNotify(AppLanguage oldWidget) => change != oldWidget.change;
}

Future<void> changeLanguage(BuildContext context, String code) async {
  try {
    await AppLanguage.of(context).change(code);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.l(
            'Could not save your language.',
            'Não foi possível salvar o idioma.',
          ),
        ),
      ),
    );
  }
}

class LanguageSetup extends StatelessWidget {
  const LanguageSetup({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Orange Scout')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Choose your language',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text('Escolha seu idioma'),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => changeLanguage(context, 'en'),
                  child: const Text('English'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => changeLanguage(context, 'pt'),
                  child: const Text('Português'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
