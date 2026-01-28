import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../services/vocabulary_service.dart';
import '../../chat/screens/chat_screen.dart';
import '../../language_select/screens/language_select_screen.dart';
import 'study_screen.dart';

/// Home screen with navigation tabs.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final currentLanguage = ref.watch(currentLanguageProvider);

    // Show language selection if no language is selected
    if (currentLanguage == null) {
      return const LanguageSelectScreen();
    }

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _HomeTab(languageCode: currentLanguage),
          StudyScreen(languageCode: currentLanguage),
          ChatScreen(languageCode: currentLanguage),
          const _ProgressTab(),
          const _SettingsTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          // Refresh statistics when navigating away from study tab (index 1)
          if (_selectedIndex == 1 && index != 1) {
            ref.invalidate(studyStatisticsProvider(currentLanguage));
          }
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school),
            label: 'Study',
          ),
          NavigationDestination(
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy),
            label: 'AI Tutor',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Progress',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

/// Home tab showing study summary and quick actions.
class _HomeTab extends ConsumerWidget {
  final String languageCode;

  const _HomeTab({required this.languageCode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final langInfo = VocabularyService.availableLanguages[languageCode];
    final theme = Theme.of(context);
    final statsAsync = ref.watch(studyStatisticsProvider(languageCode));

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.translate, size: 20),
            const SizedBox(width: 8),
            Text(langInfo?.name ?? languageCode),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(studyStatisticsProvider(languageCode));
            },
            tooltip: 'Refresh statistics',
          ),
          IconButton(
            icon: const Icon(Icons.swap_horiz),
            onPressed: () {
              ref.read(currentLanguageProvider.notifier).state = null;
            },
            tooltip: 'Change language',
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Welcome card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome back!',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Ready to learn ${langInfo?.name ?? languageCode}?',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Stats row - uses real data from provider
              statsAsync.when(
                data: (stats) => _buildStatsGrid(stats),
                loading: () => _buildStatsGrid(StudyStatistics.empty),
                error: (_, __) => _buildStatsGrid(StudyStatistics.empty),
              ),

              const Spacer(),

              // Study button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    // Navigate to study tab
                    if (context.mounted) {
                      final homeState =
                          context.findAncestorStateOfType<_HomeScreenState>();
                      // ignore: invalid_use_of_protected_member
                      homeState?.setState(() {
                        homeState._selectedIndex = 1;
                      });
                    }
                  },
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Start Studying'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatsGrid(StudyStatistics stats) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.local_fire_department,
                iconColor: Colors.orange,
                value: '${stats.learnedCount}',
                label: 'Learned',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: Icons.check_circle,
                iconColor: Colors.green,
                value: '${stats.reviewedToday}',
                label: 'Reviewed Today',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.schedule,
                iconColor: Colors.blue,
                value: '${stats.dueCount}',
                label: 'Due',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: Icons.library_books,
                iconColor: Colors.purple,
                value: '${stats.totalWords}',
                label: 'Total Words',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon, color: iconColor, size: 28),
            const SizedBox(height: 8),
            Text(
              value,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Progress tab placeholder.
class _ProgressTab extends StatelessWidget {
  const _ProgressTab();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress'),
      ),
      body: const Center(
        child: Text('Progress tracking coming soon!'),
      ),
    );
  }
}

/// Settings tab placeholder.
class _SettingsTab extends ConsumerWidget {
  const _SettingsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.language),
            title: const Text('Change Language'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              ref.read(currentLanguageProvider.notifier).state = null;
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              showAboutDialog(
                context: context,
                applicationName: 'LangLearn',
                applicationVersion: '1.0.0',
                applicationLegalese: 'AI-powered language learning',
              );
            },
          ),
        ],
      ),
    );
  }
}
