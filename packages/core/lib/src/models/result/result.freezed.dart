// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'result.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Result<E,R> {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Result<E, R>);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'Result<$E, $R>()';
}


}

/// @nodoc
class $ResultCopyWith<E,R,$Res>  {
$ResultCopyWith(Result<E, R> _, $Res Function(Result<E, R>) __);
}


/// Adds pattern-matching-related methods to [Result].
extension ResultPatterns<E,R> on Result<E, R> {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( _Error<E, R> value)?  error,TResult Function( _Success<E, R> value)?  success,required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Error() when error != null:
return error(_that);case _Success() when success != null:
return success(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( _Error<E, R> value)  error,required TResult Function( _Success<E, R> value)  success,}){
final _that = this;
switch (_that) {
case _Error():
return error(_that);case _Success():
return success(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( _Error<E, R> value)?  error,TResult? Function( _Success<E, R> value)?  success,}){
final _that = this;
switch (_that) {
case _Error() when error != null:
return error(_that);case _Success() when success != null:
return success(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( E error)?  error,TResult Function( R response)?  success,required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Error() when error != null:
return error(_that.error);case _Success() when success != null:
return success(_that.response);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( E error)  error,required TResult Function( R response)  success,}) {final _that = this;
switch (_that) {
case _Error():
return error(_that.error);case _Success():
return success(_that.response);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( E error)?  error,TResult? Function( R response)?  success,}) {final _that = this;
switch (_that) {
case _Error() when error != null:
return error(_that.error);case _Success() when success != null:
return success(_that.response);case _:
  return null;

}
}

}

/// @nodoc


class _Error<E,R> implements Result<E, R> {
   _Error(this.error);
  

 final  E error;

/// Create a copy of Result
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ErrorCopyWith<E, R, _Error<E, R>> get copyWith => __$ErrorCopyWithImpl<E, R, _Error<E, R>>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Error<E, R>&&const DeepCollectionEquality().equals(other.error, error));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(error));

@override
String toString() {
  return 'Result<$E, $R>.error(error: $error)';
}


}

/// @nodoc
abstract mixin class _$ErrorCopyWith<E,R,$Res> implements $ResultCopyWith<E, R, $Res> {
  factory _$ErrorCopyWith(_Error<E, R> value, $Res Function(_Error<E, R>) _then) = __$ErrorCopyWithImpl;
@useResult
$Res call({
 E error
});




}
/// @nodoc
class __$ErrorCopyWithImpl<E,R,$Res>
    implements _$ErrorCopyWith<E, R, $Res> {
  __$ErrorCopyWithImpl(this._self, this._then);

  final _Error<E, R> _self;
  final $Res Function(_Error<E, R>) _then;

/// Create a copy of Result
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? error = freezed,}) {
  return _then(_Error<E, R>(
freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as E,
  ));
}


}

/// @nodoc


class _Success<E,R> implements Result<E, R> {
   _Success(this.response);
  

 final  R response;

/// Create a copy of Result
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SuccessCopyWith<E, R, _Success<E, R>> get copyWith => __$SuccessCopyWithImpl<E, R, _Success<E, R>>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Success<E, R>&&const DeepCollectionEquality().equals(other.response, response));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(response));

@override
String toString() {
  return 'Result<$E, $R>.success(response: $response)';
}


}

/// @nodoc
abstract mixin class _$SuccessCopyWith<E,R,$Res> implements $ResultCopyWith<E, R, $Res> {
  factory _$SuccessCopyWith(_Success<E, R> value, $Res Function(_Success<E, R>) _then) = __$SuccessCopyWithImpl;
@useResult
$Res call({
 R response
});




}
/// @nodoc
class __$SuccessCopyWithImpl<E,R,$Res>
    implements _$SuccessCopyWith<E, R, $Res> {
  __$SuccessCopyWithImpl(this._self, this._then);

  final _Success<E, R> _self;
  final $Res Function(_Success<E, R>) _then;

/// Create a copy of Result
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? response = freezed,}) {
  return _then(_Success<E, R>(
freezed == response ? _self.response : response // ignore: cast_nullable_to_non_nullable
as R,
  ));
}


}

// dart format on
