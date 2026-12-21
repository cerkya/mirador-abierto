import 'package:freezed_annotation/freezed_annotation.dart';

part 'result.freezed.dart';

@freezed
class Result<E, R> with _$Result<E, R> {
  factory Result.error(E error) = _Error;
  factory Result.success(R response) = _Success;
}
