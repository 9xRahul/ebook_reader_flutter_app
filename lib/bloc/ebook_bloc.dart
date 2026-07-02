import 'package:flutter_bloc/flutter_bloc.dart';
import 'ebook_event.dart';
import 'ebook_state.dart';
import '../services/api_service.dart';

class EbookBloc extends Bloc<EbookEvent, EbookState> {
  EbookBloc() : super(EbookInitial()) {
    on<FetchEbooks>(_onFetchEbooks);
    on<SearchEbooks>(_onSearchEbooks);
    on<DeleteEbook>(_onDeleteEbook);
    on<LoadCachedEbooks>(_onLoadCachedEbooks);
  }

  Future<void> _onLoadCachedEbooks(LoadCachedEbooks event, Emitter<EbookState> emit) async {
    emit(EbookLoading());
    try {
      final ebooks = await ApiService.getCachedEbooks();
      if (ebooks.isEmpty) {
        emit(EbookEmpty());
      } else {
        emit(EbookLoaded(ebooks));
      }
    } catch (e) {
      emit(EbookError(e.toString()));
    }
  }

  Future<void> _onFetchEbooks(FetchEbooks event, Emitter<EbookState> emit) async {
    emit(EbookLoading());
    try {
      final ebooks = await ApiService.fetchEbooks();
      if (ebooks.isEmpty) {
        emit(EbookEmpty());
      } else {
        emit(EbookLoaded(ebooks));
      }
    } catch (e) {
      emit(EbookError(e.toString()));
    }
  }

  Future<void> _onSearchEbooks(SearchEbooks event, Emitter<EbookState> emit) async {
    emit(EbookLoading());
    try {
      final ebooks = await ApiService.searchEbooks(event.query);
      if (ebooks.isEmpty) {
        emit(EbookEmpty());
      } else {
        emit(EbookLoaded(ebooks));
      }
    } catch (e) {
      emit(EbookError(e.toString()));
    }
  }

  Future<void> _onDeleteEbook(DeleteEbook event, Emitter<EbookState> emit) async {
    // Keep a reference to the current loaded state if possible
    final currentState = state;
    List<dynamic> currentEbooks = [];
    if (currentState is EbookLoaded) {
      currentEbooks = currentState.ebooks;
    }

    emit(EbookLoading());
    try {
      await ApiService.deleteEbook(event.id);
      // After successful deletion, refetch or remove from list. 
      // We will just refetch to ensure sync with server.
      add(FetchEbooks());
    } catch (e) {
      emit(EbookError(e.toString()));
      // Optionally restore previous state
      if (currentEbooks.isNotEmpty) {
        emit(EbookLoaded(currentEbooks.cast()));
      }
    }
  }
}
