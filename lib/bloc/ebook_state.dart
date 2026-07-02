import 'package:equatable/equatable.dart';
import '../models/ebook.dart';

abstract class EbookState extends Equatable {
  const EbookState();
  
  @override
  List<Object> get props => [];
}

class EbookInitial extends EbookState {}

class EbookLoading extends EbookState {}

class EbookLoaded extends EbookState {
  final List<Ebook> ebooks;

  const EbookLoaded(this.ebooks);

  @override
  List<Object> get props => [ebooks];
}

class EbookEmpty extends EbookState {}

class EbookError extends EbookState {
  final String message;

  const EbookError(this.message);

  @override
  List<Object> get props => [message];
}

class EbookActionSuccess extends EbookState {
  final String message;
  
  const EbookActionSuccess(this.message);

  @override
  List<Object> get props => [message];
}
