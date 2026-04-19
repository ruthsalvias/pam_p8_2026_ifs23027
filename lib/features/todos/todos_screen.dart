// lib/features/todos/todos_screen.dart

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/route_constants.dart';
import '../../providers/auth_provider.dart';
import '../../providers/todo_provider.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../../shared/widgets/error_widget.dart';
import '../../shared/widgets/loading_widget.dart';
import '../../shared/widgets/top_app_bar_widget.dart';

class TodosScreen extends StatefulWidget {
  const TodosScreen({super.key});

  @override
  State<TodosScreen> createState() => _TodosScreenState();
}

class _TodosScreenState extends State<TodosScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData(refresh: true));
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      final token = context.read<AuthProvider>().authToken;
      if (token != null) {
        context.read<TodoProvider>().loadTodos(authToken: token, refresh: false);
      }
    }
  }

  void _loadData({bool refresh = true}) {
    final token = context.read<AuthProvider>().authToken;
    if (token != null) {
      context.read<TodoProvider>().loadTodos(authToken: token, refresh: refresh);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TodoProvider>();
    final token    = context.read<AuthProvider>().authToken ?? '';
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: TopAppBarWidget(
        title: 'Todo Saya',
        withSearch: true,
        searchHint: 'Cari todo...',
        onSearchChanged: (query) {
          context.read<TodoProvider>().updateSearchQuery(query, authToken: token);
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context
            .push(RouteConstants.todosAdd)
            .then((_) => _loadData(refresh: true)),
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
      body: Column(
        children: [
          // ── Filter Section ──
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<bool?>(
                segments: const [
                  ButtonSegment<bool?>(
                    value: null,
                    label: Text('Semua'),
                    icon: Icon(Icons.list),
                  ),
                  ButtonSegment<bool?>(
                    value: true,
                    label: Text('Selesai'),
                    icon: Icon(Icons.check_circle),
                  ),
                  ButtonSegment<bool?>(
                    value: false,
                    label: Text('Belum'),
                    icon: Icon(Icons.pending),
                  ),
                ],
                selected: {provider.filterIsDone},
                onSelectionChanged: (newSelection) {
                  context.read<TodoProvider>().updateFilter(newSelection.first, authToken: token);
                },
                showSelectedIcon: false,
              ),
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => _loadData(refresh: true),
              child: Builder(
                builder: (context) {
                  if (provider.status == TodoStatus.loading && !provider.isFetchingMore) {
                    return const LoadingWidget(message: 'Memuat todo...');
                  }

                  if (provider.status == TodoStatus.error) {
                    return AppErrorWidget(message: provider.errorMessage, onRetry: () => _loadData(refresh: true));
                  }

                  if (provider.todos.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.inbox_outlined,
                              size: 64,
                              color: Theme.of(context).colorScheme.outline),
                          const SizedBox(height: 16),
                          const Text(
                            'Belum ada todo.\nKetuk + untuk menambahkan.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                    itemCount: provider.todos.length + (provider.hasMore ? 1 : 0),
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      if (i == provider.todos.length) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16.0),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }

                      final todo = provider.todos[i];
                      return _TodoCard(
                        todo: todo,
                        onTap: () => context
                            .push(RouteConstants.todosDetail(todo.id))
                            .then((_) => _loadData(refresh: true)),
                        onToggle: () async {
                          final success = await provider.editTodo(
                            authToken:   token,
                            todoId:      todo.id,
                            title:       todo.title,
                            description: todo.description,
                            isDone:      !todo.isDone,
                          );
                          if (!success && mounted) {
                            showAppSnackBar(context,
                                message: provider.errorMessage,
                                type: SnackBarType.error);
                          }
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodoCard extends StatelessWidget {
  const _TodoCard({
    required this.todo,
    required this.onTap,
    required this.onToggle,
  });

  final todo;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDone = todo.isDone;

    return Container(
      decoration: BoxDecoration(
        color: isDone ? colorScheme.surfaceVariant.withOpacity(0.3) : colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: isDone ? Colors.green.withOpacity(0.2) : colorScheme.outlineVariant,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                GestureDetector(
                  onTap: onToggle,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDone ? Colors.green : Colors.transparent,
                      border: Border.all(
                        color: isDone ? Colors.green : colorScheme.primary,
                        width: 2,
                      ),
                    ),
                    child: isDone
                      ? const Icon(Icons.check, size: 20, color: Colors.white)
                      : null,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        todo.title,
                        style: TextStyle(
                          decoration: isDone ? TextDecoration.lineThrough : null,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: isDone ? colorScheme.onSurfaceVariant : colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        todo.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: colorScheme.onSurfaceVariant.withOpacity(0.5)
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
