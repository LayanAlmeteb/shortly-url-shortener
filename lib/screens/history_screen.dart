import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../models/short_link.dart';
import '../utils/app_route_observer.dart';
import '../widgets/app_footer.dart';
import '../widgets/history_link_card.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> with RouteAware {
  AppController get controller => widget.controller;
  ModalRoute<dynamic>? _route;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.refreshHistory();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == null || identical(route, _route)) return;
    if (_route != null) appRouteObserver.unsubscribe(this);
    _route = route;
    appRouteObserver.subscribe(this, route);
  }

  @override
  void didPopNext() {
    controller.refreshHistory();
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    super.dispose();
  }

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String message,
  ) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Confirm'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showMessage(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: isError
              ? SnackBarAction(
                  label: 'Still having trouble? Contact support',
                  textColor: Colors.white,
                  onPressed: () => Navigator.pushNamed(context, '/support'),
                )
              : null,
        ),
      );
  }

  Future<void> _refreshHistory({bool showResult = false}) async {
    final ok = await controller.refreshHistory();
    if (!mounted || !showResult) return;
    final message = controller.historyRefreshMessage;
    _showMessage(
      context,
      ok ? 'History is up to date.' : message ?? 'History refresh failed.',
      isError: !ok,
    );
  }

  Future<void> _handle(
    BuildContext context,
    ShortLink link,
    HistoryAction action,
  ) async {
    bool ok;
    switch (action) {
      case HistoryAction.refresh:
        ok = await controller.refresh(link.id);
      case HistoryAction.disable:
        if (!await _confirm(
          context,
          'Disable link?',
          'Visitors will no longer be redirected.',
        )) {
          return;
        }
        ok = await controller.setActive(link.id, active: false);
      case HistoryAction.reactivate:
        ok = await controller.setActive(link.id, active: true);
      case HistoryAction.delete:
        if (!await _confirm(
          context,
          'Delete link?',
          'This permanently deletes the server link and cannot be undone.',
        )) {
          return;
        }
        ok = await controller.delete(link.id);
    }
    if (!context.mounted) return;
    _showMessage(
      context,
      ok ? 'Link updated.' : controller.errorMessage ?? 'Action failed.',
      isError: !ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          IconButton(
            key: const Key('history-help-support-button'),
            tooltip: 'Help & Support',
            onPressed: () => Navigator.pushNamed(context, '/support'),
            icon: const Icon(Icons.help_outline),
          ),
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) => controller.isRefreshingHistory
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    key: const Key('history-refresh-button'),
                    tooltip: 'Refresh history',
                    onPressed: () => _refreshHistory(showResult: true),
                    icon: const Icon(Icons.refresh),
                  ),
          ),
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) => IconButton(
              tooltip: 'Clear local history',
              onPressed: controller.history.isEmpty
                  ? null
                  : () async {
                      final confirmed = await _confirm(
                        context,
                        'Clear local history?',
                        'This removes history from this device. The server links will continue working.',
                      );
                      if (confirmed) await controller.clearHistory();
                    },
              icon: const Icon(Icons.delete_sweep),
            ),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final content = controller.isLoadingHistory
              ? const Center(child: CircularProgressIndicator())
              : controller.history.isEmpty
              ? const _EmptyHistory()
              : RefreshIndicator(
                  onRefresh: _refreshHistory,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      Widget cardAt(int index) {
                        final link = controller.history[index];
                        return HistoryLinkCard(
                          key: ValueKey(link.id),
                          link: link,
                          onAction: (action) => _handle(context, link, action),
                        );
                      }

                      if (constraints.maxWidth < 950) {
                        return ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: controller.history.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 16),
                          itemBuilder: (context, index) => cardAt(index),
                        );
                      }

                      return GridView.builder(
                        padding: const EdgeInsets.all(20),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          mainAxisExtent: 360,
                        ),
                        itemCount: controller.history.length,
                        itemBuilder: (context, index) => cardAt(index),
                      );
                    },
                  ),
                );
          return Column(
            children: [
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: content,
                  ),
                ),
              ),
              const AppFooter(),
            ],
          );
        },
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('history-empty-state'),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.link_off, size: 64),
            const SizedBox(height: 16),
            Text(
              'No shortened links yet',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Create your first link on the home screen. It will appear here.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
