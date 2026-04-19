// lib/providers/todo_provider.dart

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../data/models/todo_model.dart';
import '../data/services/todo_repository.dart';

enum TodoStatus { initial, loading, success, error }

class TodoProvider extends ChangeNotifier {
  TodoProvider({TodoRepository? repository})
      : _repository = repository ?? TodoRepository();

  final TodoRepository _repository;

  // ── State ────────────────────────────────────
  TodoStatus _status = TodoStatus.initial;
  List<TodoModel> _todos = [];
  TodoModel? _selectedTodo;
  String _errorMessage = '';
  String _searchQuery = '';

  // Pagination State
  int _currentPage = 1;
  bool _hasMore = true;
  bool _isFetchingMore = false;

  // Filter State
  bool? _filterIsDone;

  // ── Getters ──────────────────────────────────
  TodoStatus get status       => _status;
  TodoModel? get selectedTodo => _selectedTodo;
  String get errorMessage     => _errorMessage;
  bool get hasMore            => _hasMore;
  bool get isFetchingMore     => _isFetchingMore;
  bool? get filterIsDone      => _filterIsDone;

  List<TodoModel> get todos {
    // Note: Filtering is now handled on the server side via API parameters
    // But we still have search query locally or can be passed to API.
    // For now, let's keep the local search for immediate feedback if needed,
    // but the requirement for pagination implies server-side filtering is better.
    return List.unmodifiable(_todos);
  }

  int get totalTodos   => _todos.length;
  int get doneTodos    => _todos.where((t) => t.isDone).length;
  int get pendingTodos => _todos.where((t) => !t.isDone).length;

  double get completionPercentage {
    if (totalTodos == 0) return 0;
    return doneTodos / totalTodos;
  }

  // ── Load Todos (Initial / Refresh) ────────────
  Future<void> loadTodos({
    required String authToken,
    bool? isDone,
    String search = '',
    bool refresh = true,
  }) async {
    if (refresh) {
      _currentPage = 1;
      _hasMore = true;
      _filterIsDone = isDone;
      _searchQuery = search;
      _setStatus(TodoStatus.loading);
    } else {
      if (!_hasMore || _isFetchingMore) return;
      _isFetchingMore = true;
      notifyListeners();
    }

    final result = await _repository.getTodos(
      authToken: authToken,
      search: _searchQuery,
      page: _currentPage,
      perPage: 10,
      isDone: _filterIsDone,
    );

    if (result.success && result.data != null) {
      final List<TodoModel> fetchedTodos = result.data!['todos'] as List<TodoModel>;

      if (refresh) {
        _todos = fetchedTodos;
      } else {
        _todos.addAll(fetchedTodos);
      }

      // Simple way to check if there's more: if we got less than perPage, there's no more.
      // Alternatively, check meta data if provided by API.
      if (fetchedTodos.length < 10) {
        _hasMore = false;
      } else {
        _currentPage++;
      }

      _setStatus(TodoStatus.success);
    } else {
      _errorMessage = result.message;
      _setStatus(TodoStatus.error);
    }
    _isFetchingMore = false;
    notifyListeners();
  }

  // ── Load Single Todo ──────────────────────────
  Future<void> loadTodoById({
    required String authToken,
    required String todoId,
  }) async {
    _setStatus(TodoStatus.loading);
    final result = await _repository.getTodoById(
        authToken: authToken, todoId: todoId);
    if (result.success && result.data != null) {
      _selectedTodo = result.data;
      _setStatus(TodoStatus.success);
    } else {
      _errorMessage = result.message;
      _setStatus(TodoStatus.error);
    }
  }

  // ── Create Todo ───────────────────────────────
  Future<bool> addTodo({
    required String authToken,
    required String title,
    required String description,
  }) async {
    _setStatus(TodoStatus.loading);
    final result = await _repository.createTodo(
      authToken:   authToken,
      title:       title,
      description: description,
    );
    if (result.success) {
      await loadTodos(authToken: authToken, refresh: true);
      return true;
    }
    _errorMessage = result.message;
    _setStatus(TodoStatus.error);
    return false;
  }

  // ── Update Todo ───────────────────────────────
  Future<bool> editTodo({
    required String authToken,
    required String todoId,
    required String title,
    required String description,
    required bool isDone,
  }) async {
    // Instead of full loading state, maybe we want a "silent" update or just for this item
    // For simplicity, let's keep it consistent.
    final result = await _repository.updateTodo(
      authToken:   authToken,
      todoId:      todoId,
      title:       title,
      description: description,
      isDone:      isDone,
    );
    if (result.success) {
      // Update local item to avoid full reload
      final index = _todos.indexWhere((t) => t.id == todoId);
      if (index != -1) {
        final old = _todos[index];
        _todos[index] = TodoModel(
          id: old.id,
          userId: old.userId,
          title: title,
          description: description,
          isDone: isDone,
          urlCover: old.urlCover,
          createdAt: old.createdAt,
          updatedAt: DateTime.now().toIso8601String(),
        );
      }

      if (_selectedTodo?.id == todoId) {
         _selectedTodo = TodoModel(
          id: _selectedTodo!.id,
          userId: _selectedTodo!.userId,
          title: title,
          description: description,
          isDone: isDone,
          urlCover: _selectedTodo!.urlCover,
          createdAt: _selectedTodo!.createdAt,
          updatedAt: DateTime.now().toIso8601String(),
        );
      }
      notifyListeners();
      return true;
    }
    _errorMessage = result.message;
    notifyListeners();
    return false;
  }

  // ── Update Cover ──────────────────────────────
  Future<bool> updateCover({
    required String authToken,
    required String todoId,
    File? imageFile,
    Uint8List? imageBytes,
    String imageFilename = 'cover.jpg',
  }) async {
    _setStatus(TodoStatus.loading);
    final result = await _repository.updateTodoCover(
      authToken:     authToken,
      todoId:        todoId,
      imageFile:     imageFile,
      imageBytes:    imageBytes,
      imageFilename: imageFilename,
    );
    if (result.success) {
      // Reload this specific todo to get new cover URL
      final detailResult = await _repository.getTodoById(authToken: authToken, todoId: todoId);
      if (detailResult.success && detailResult.data != null) {
        _selectedTodo = detailResult.data;
        final index = _todos.indexWhere((t) => t.id == todoId);
        if (index != -1) {
          _todos[index] = detailResult.data!;
        }
      }
      _setStatus(TodoStatus.success);
      return true;
    }
    _errorMessage = result.message;
    _setStatus(TodoStatus.error);
    return false;
  }

  // ── Delete Todo ───────────────────────────────
  Future<bool> removeTodo({
    required String authToken,
    required String todoId,
  }) async {
    _setStatus(TodoStatus.loading);
    final result = await _repository.deleteTodo(
        authToken: authToken, todoId: todoId);
    if (result.success) {
      _todos.removeWhere((t) => t.id == todoId);
      _selectedTodo = null;
      _setStatus(TodoStatus.success);
      return true;
    }
    _errorMessage = result.message;
    _setStatus(TodoStatus.error);
    return false;
  }

  // ── Search & Filter ───────────────────────────
  void updateSearchQuery(String query, {required String authToken}) {
    _searchQuery = query;
    loadTodos(authToken: authToken, search: query, isDone: _filterIsDone, refresh: true);
  }

  void updateFilter(bool? isDone, {required String authToken}) {
    _filterIsDone = isDone;
    loadTodos(authToken: authToken, search: _searchQuery, isDone: isDone, refresh: true);
  }

  void clearSelectedTodo() {
    _selectedTodo = null;
    notifyListeners();
  }

  void _setStatus(TodoStatus status) {
    _status = status;
    notifyListeners();
  }
}
