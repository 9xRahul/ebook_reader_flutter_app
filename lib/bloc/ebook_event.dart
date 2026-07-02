import 'package:equatable/equatable.dart';

abstract class EbookEvent extends Equatable {
  const EbookEvent();

  @override
  List<Object> get props => [];
}

class FetchEbooks extends EbookEvent {}

class SearchEbooks extends EbookEvent {
  final String query;

  const SearchEbooks(this.query);

  @override
  List<Object> get props => [query];
}

class DeleteEbook extends EbookEvent {
  final String id;

  const DeleteEbook(this.id);

  @override
  List<Object> get props => [id];
}

class LoadCachedEbooks extends EbookEvent {}
