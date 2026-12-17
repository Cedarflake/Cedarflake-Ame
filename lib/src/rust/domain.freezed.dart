// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'domain.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$GalleryCollection {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GalleryCollection);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'GalleryCollection()';
}


}

/// @nodoc
class $GalleryCollectionCopyWith<$Res>  {
$GalleryCollectionCopyWith(GalleryCollection _, $Res Function(GalleryCollection) __);
}


/// Adds pattern-matching-related methods to [GalleryCollection].
extension GalleryCollectionPatterns on GalleryCollection {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( GalleryCollection_Library value)?  library_,TResult Function( GalleryCollection_Favorites value)?  favorites,TResult Function( GalleryCollection_Album value)?  album,TResult Function( GalleryCollection_SmartAlbum value)?  smartAlbum,TResult Function( GalleryCollection_Person value)?  person,TResult Function( GalleryCollection_OnThisDay value)?  onThisDay,required TResult orElse(),}){
final _that = this;
switch (_that) {
case GalleryCollection_Library() when library_ != null:
return library_(_that);case GalleryCollection_Favorites() when favorites != null:
return favorites(_that);case GalleryCollection_Album() when album != null:
return album(_that);case GalleryCollection_SmartAlbum() when smartAlbum != null:
return smartAlbum(_that);case GalleryCollection_Person() when person != null:
return person(_that);case GalleryCollection_OnThisDay() when onThisDay != null:
return onThisDay(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( GalleryCollection_Library value)  library_,required TResult Function( GalleryCollection_Favorites value)  favorites,required TResult Function( GalleryCollection_Album value)  album,required TResult Function( GalleryCollection_SmartAlbum value)  smartAlbum,required TResult Function( GalleryCollection_Person value)  person,required TResult Function( GalleryCollection_OnThisDay value)  onThisDay,}){
final _that = this;
switch (_that) {
case GalleryCollection_Library():
return library_(_that);case GalleryCollection_Favorites():
return favorites(_that);case GalleryCollection_Album():
return album(_that);case GalleryCollection_SmartAlbum():
return smartAlbum(_that);case GalleryCollection_Person():
return person(_that);case GalleryCollection_OnThisDay():
return onThisDay(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( GalleryCollection_Library value)?  library_,TResult? Function( GalleryCollection_Favorites value)?  favorites,TResult? Function( GalleryCollection_Album value)?  album,TResult? Function( GalleryCollection_SmartAlbum value)?  smartAlbum,TResult? Function( GalleryCollection_Person value)?  person,TResult? Function( GalleryCollection_OnThisDay value)?  onThisDay,}){
final _that = this;
switch (_that) {
case GalleryCollection_Library() when library_ != null:
return library_(_that);case GalleryCollection_Favorites() when favorites != null:
return favorites(_that);case GalleryCollection_Album() when album != null:
return album(_that);case GalleryCollection_SmartAlbum() when smartAlbum != null:
return smartAlbum(_that);case GalleryCollection_Person() when person != null:
return person(_that);case GalleryCollection_OnThisDay() when onThisDay != null:
return onThisDay(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  library_,TResult Function()?  favorites,TResult Function( String albumId)?  album,TResult Function( String? categoryId,  ClassificationReviewFilter review)?  smartAlbum,TResult Function( BigInt personId,  BigInt cursor)?  person,TResult Function( String today,  int? year,  bool skipScreenshots,  List<String> excludedRoots,  List<String> hiddenAssets)?  onThisDay,required TResult orElse(),}) {final _that = this;
switch (_that) {
case GalleryCollection_Library() when library_ != null:
return library_();case GalleryCollection_Favorites() when favorites != null:
return favorites();case GalleryCollection_Album() when album != null:
return album(_that.albumId);case GalleryCollection_SmartAlbum() when smartAlbum != null:
return smartAlbum(_that.categoryId,_that.review);case GalleryCollection_Person() when person != null:
return person(_that.personId,_that.cursor);case GalleryCollection_OnThisDay() when onThisDay != null:
return onThisDay(_that.today,_that.year,_that.skipScreenshots,_that.excludedRoots,_that.hiddenAssets);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  library_,required TResult Function()  favorites,required TResult Function( String albumId)  album,required TResult Function( String? categoryId,  ClassificationReviewFilter review)  smartAlbum,required TResult Function( BigInt personId,  BigInt cursor)  person,required TResult Function( String today,  int? year,  bool skipScreenshots,  List<String> excludedRoots,  List<String> hiddenAssets)  onThisDay,}) {final _that = this;
switch (_that) {
case GalleryCollection_Library():
return library_();case GalleryCollection_Favorites():
return favorites();case GalleryCollection_Album():
return album(_that.albumId);case GalleryCollection_SmartAlbum():
return smartAlbum(_that.categoryId,_that.review);case GalleryCollection_Person():
return person(_that.personId,_that.cursor);case GalleryCollection_OnThisDay():
return onThisDay(_that.today,_that.year,_that.skipScreenshots,_that.excludedRoots,_that.hiddenAssets);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  library_,TResult? Function()?  favorites,TResult? Function( String albumId)?  album,TResult? Function( String? categoryId,  ClassificationReviewFilter review)?  smartAlbum,TResult? Function( BigInt personId,  BigInt cursor)?  person,TResult? Function( String today,  int? year,  bool skipScreenshots,  List<String> excludedRoots,  List<String> hiddenAssets)?  onThisDay,}) {final _that = this;
switch (_that) {
case GalleryCollection_Library() when library_ != null:
return library_();case GalleryCollection_Favorites() when favorites != null:
return favorites();case GalleryCollection_Album() when album != null:
return album(_that.albumId);case GalleryCollection_SmartAlbum() when smartAlbum != null:
return smartAlbum(_that.categoryId,_that.review);case GalleryCollection_Person() when person != null:
return person(_that.personId,_that.cursor);case GalleryCollection_OnThisDay() when onThisDay != null:
return onThisDay(_that.today,_that.year,_that.skipScreenshots,_that.excludedRoots,_that.hiddenAssets);case _:
  return null;

}
}

}

/// @nodoc


class GalleryCollection_Library extends GalleryCollection {
  const GalleryCollection_Library(): super._();







@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GalleryCollection_Library);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'GalleryCollection.library_()';
}


}




/// @nodoc


class GalleryCollection_Favorites extends GalleryCollection {
  const GalleryCollection_Favorites(): super._();







@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GalleryCollection_Favorites);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'GalleryCollection.favorites()';
}


}




/// @nodoc


class GalleryCollection_Album extends GalleryCollection {
  const GalleryCollection_Album({required this.albumId}): super._();


 final  String albumId;

/// Create a copy of GalleryCollection
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GalleryCollection_AlbumCopyWith<GalleryCollection_Album> get copyWith => _$GalleryCollection_AlbumCopyWithImpl<GalleryCollection_Album>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GalleryCollection_Album&&(identical(other.albumId, albumId) || other.albumId == albumId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,albumId);
}

@override
String toString() {
    return 'GalleryCollection.album(albumId: $albumId)';
}


}

/// @nodoc
abstract mixin class $GalleryCollection_AlbumCopyWith<$Res> implements $GalleryCollectionCopyWith<$Res> {
  factory $GalleryCollection_AlbumCopyWith(GalleryCollection_Album value, $Res Function(GalleryCollection_Album) _then) = _$GalleryCollection_AlbumCopyWithImpl;
@useResult
$Res call({
 String albumId
});




}
/// @nodoc
class _$GalleryCollection_AlbumCopyWithImpl<$Res>
    implements $GalleryCollection_AlbumCopyWith<$Res> {
  _$GalleryCollection_AlbumCopyWithImpl(this._self, this._then);

  final GalleryCollection_Album _self;
  final $Res Function(GalleryCollection_Album) _then;

/// Create a copy of GalleryCollection
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? albumId = null,}) {
  return _then(GalleryCollection_Album(
albumId: null == albumId ? _self.albumId : albumId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class GalleryCollection_SmartAlbum extends GalleryCollection {
  const GalleryCollection_SmartAlbum({this.categoryId, required this.review}): super._();


 final  String? categoryId;
 final  ClassificationReviewFilter review;

/// Create a copy of GalleryCollection
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GalleryCollection_SmartAlbumCopyWith<GalleryCollection_SmartAlbum> get copyWith => _$GalleryCollection_SmartAlbumCopyWithImpl<GalleryCollection_SmartAlbum>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GalleryCollection_SmartAlbum&&(identical(other.categoryId, categoryId) || other.categoryId == categoryId)&&(identical(other.review, review) || other.review == review));
}


@override
int get hashCode {
    return Object.hash(runtimeType,categoryId,review);
}

@override
String toString() {
    return 'GalleryCollection.smartAlbum(categoryId: $categoryId, review: $review)';
}


}

/// @nodoc
abstract mixin class $GalleryCollection_SmartAlbumCopyWith<$Res> implements $GalleryCollectionCopyWith<$Res> {
  factory $GalleryCollection_SmartAlbumCopyWith(GalleryCollection_SmartAlbum value, $Res Function(GalleryCollection_SmartAlbum) _then) = _$GalleryCollection_SmartAlbumCopyWithImpl;
@useResult
$Res call({
 String? categoryId, ClassificationReviewFilter review
});




}
/// @nodoc
class _$GalleryCollection_SmartAlbumCopyWithImpl<$Res>
    implements $GalleryCollection_SmartAlbumCopyWith<$Res> {
  _$GalleryCollection_SmartAlbumCopyWithImpl(this._self, this._then);

  final GalleryCollection_SmartAlbum _self;
  final $Res Function(GalleryCollection_SmartAlbum) _then;

/// Create a copy of GalleryCollection
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? categoryId = freezed,Object? review = null,}) {
  return _then(GalleryCollection_SmartAlbum(
categoryId: freezed == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as String?,review: null == review ? _self.review : review // ignore: cast_nullable_to_non_nullable
as ClassificationReviewFilter,
  ));
}


}

/// @nodoc


class GalleryCollection_Person extends GalleryCollection {
  const GalleryCollection_Person({required this.personId, required this.cursor}): super._();


 final  BigInt personId;
 final  BigInt cursor;

/// Create a copy of GalleryCollection
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GalleryCollection_PersonCopyWith<GalleryCollection_Person> get copyWith => _$GalleryCollection_PersonCopyWithImpl<GalleryCollection_Person>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GalleryCollection_Person&&(identical(other.personId, personId) || other.personId == personId)&&(identical(other.cursor, cursor) || other.cursor == cursor));
}


@override
int get hashCode {
    return Object.hash(runtimeType,personId,cursor);
}

@override
String toString() {
    return 'GalleryCollection.person(personId: $personId, cursor: $cursor)';
}


}

/// @nodoc
abstract mixin class $GalleryCollection_PersonCopyWith<$Res> implements $GalleryCollectionCopyWith<$Res> {
  factory $GalleryCollection_PersonCopyWith(GalleryCollection_Person value, $Res Function(GalleryCollection_Person) _then) = _$GalleryCollection_PersonCopyWithImpl;
@useResult
$Res call({
 BigInt personId, BigInt cursor
});




}
/// @nodoc
class _$GalleryCollection_PersonCopyWithImpl<$Res>
    implements $GalleryCollection_PersonCopyWith<$Res> {
  _$GalleryCollection_PersonCopyWithImpl(this._self, this._then);

  final GalleryCollection_Person _self;
  final $Res Function(GalleryCollection_Person) _then;

/// Create a copy of GalleryCollection
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? personId = null,Object? cursor = null,}) {
  return _then(GalleryCollection_Person(
personId: null == personId ? _self.personId : personId // ignore: cast_nullable_to_non_nullable
as BigInt,cursor: null == cursor ? _self.cursor : cursor // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class GalleryCollection_OnThisDay extends GalleryCollection {
  const GalleryCollection_OnThisDay({required this.today, this.year, required this.skipScreenshots, required  List<String> excludedRoots, required  List<String> hiddenAssets}): _excludedRoots = excludedRoots,_hiddenAssets = hiddenAssets,super._();


 final  String today;
 final  int? year;
 final  bool skipScreenshots;
 final  List<String> _excludedRoots;
 List<String> get excludedRoots {
  if (_excludedRoots is EqualUnmodifiableListView) return _excludedRoots;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_excludedRoots);
}

 final  List<String> _hiddenAssets;
 List<String> get hiddenAssets {
  if (_hiddenAssets is EqualUnmodifiableListView) return _hiddenAssets;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_hiddenAssets);
}


/// Create a copy of GalleryCollection
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GalleryCollection_OnThisDayCopyWith<GalleryCollection_OnThisDay> get copyWith => _$GalleryCollection_OnThisDayCopyWithImpl<GalleryCollection_OnThisDay>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GalleryCollection_OnThisDay&&(identical(other.today, today) || other.today == today)&&(identical(other.year, year) || other.year == year)&&(identical(other.skipScreenshots, skipScreenshots) || other.skipScreenshots == skipScreenshots)&&const DeepCollectionEquality().equals(other.excludedRoots, _excludedRoots)&&const DeepCollectionEquality().equals(other.hiddenAssets, _hiddenAssets));
}


@override
int get hashCode {
    return Object.hash(runtimeType,today,year,skipScreenshots,const DeepCollectionEquality().hash(_excludedRoots),const DeepCollectionEquality().hash(_hiddenAssets));
}

@override
String toString() {
    return 'GalleryCollection.onThisDay(today: $today, year: $year, skipScreenshots: $skipScreenshots, excludedRoots: $excludedRoots, hiddenAssets: $hiddenAssets)';
}


}

/// @nodoc
abstract mixin class $GalleryCollection_OnThisDayCopyWith<$Res> implements $GalleryCollectionCopyWith<$Res> {
  factory $GalleryCollection_OnThisDayCopyWith(GalleryCollection_OnThisDay value, $Res Function(GalleryCollection_OnThisDay) _then) = _$GalleryCollection_OnThisDayCopyWithImpl;
@useResult
$Res call({
 String today, int? year, bool skipScreenshots, List<String> excludedRoots, List<String> hiddenAssets
});




}
/// @nodoc
class _$GalleryCollection_OnThisDayCopyWithImpl<$Res>
    implements $GalleryCollection_OnThisDayCopyWith<$Res> {
  _$GalleryCollection_OnThisDayCopyWithImpl(this._self, this._then);

  final GalleryCollection_OnThisDay _self;
  final $Res Function(GalleryCollection_OnThisDay) _then;

/// Create a copy of GalleryCollection
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? today = null,Object? year = freezed,Object? skipScreenshots = null,Object? excludedRoots = null,Object? hiddenAssets = null,}) {
  return _then(GalleryCollection_OnThisDay(
today: null == today ? _self.today : today // ignore: cast_nullable_to_non_nullable
as String,year: freezed == year ? _self.year : year // ignore: cast_nullable_to_non_nullable
as int?,skipScreenshots: null == skipScreenshots ? _self.skipScreenshots : skipScreenshots // ignore: cast_nullable_to_non_nullable
as bool,excludedRoots: null == excludedRoots ? _self._excludedRoots : excludedRoots // ignore: cast_nullable_to_non_nullable
as List<String>,hiddenAssets: null == hiddenAssets ? _self._hiddenAssets : hiddenAssets // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc
mixin _$PreviewCleanupEvent {

 String get operationId;
/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PreviewCleanupEventCopyWith<PreviewCleanupEvent> get copyWith => _$PreviewCleanupEventCopyWithImpl<PreviewCleanupEvent>(this as PreviewCleanupEvent, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PreviewCleanupEvent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PreviewCleanupEvent&&(identical(other.operationId, _this.operationId) || other.operationId == _this.operationId));
}


@override
int get hashCode {
  final _this = this as PreviewCleanupEvent;
  return Object.hash(runtimeType,_this.operationId);
}

@override
String toString() {
  final _this = this as PreviewCleanupEvent;
  return 'PreviewCleanupEvent(operationId: ${_this.operationId})';
}


}

/// @nodoc
abstract mixin class $PreviewCleanupEventCopyWith<$Res>  {
  factory $PreviewCleanupEventCopyWith(PreviewCleanupEvent value, $Res Function(PreviewCleanupEvent) _then) = _$PreviewCleanupEventCopyWithImpl;
@useResult
$Res call({
 String operationId
});




}
/// @nodoc
class _$PreviewCleanupEventCopyWithImpl<$Res>
    implements $PreviewCleanupEventCopyWith<$Res> {
  _$PreviewCleanupEventCopyWithImpl(this._self, this._then);

  final PreviewCleanupEvent _self;
  final $Res Function(PreviewCleanupEvent) _then;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? operationId = null,}) {
  return _then(_self.copyWith(
operationId: null == operationId ? _self.operationId : operationId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [PreviewCleanupEvent].
extension PreviewCleanupEventPatterns on PreviewCleanupEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( PreviewCleanupEvent_Started value)?  started,TResult Function( PreviewCleanupEvent_Progress value)?  progress,TResult Function( PreviewCleanupEvent_Issue value)?  issue,TResult Function( PreviewCleanupEvent_Completed value)?  completed,TResult Function( PreviewCleanupEvent_Cancelled value)?  cancelled,TResult Function( PreviewCleanupEvent_Failed value)?  failed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case PreviewCleanupEvent_Started() when started != null:
return started(_that);case PreviewCleanupEvent_Progress() when progress != null:
return progress(_that);case PreviewCleanupEvent_Issue() when issue != null:
return issue(_that);case PreviewCleanupEvent_Completed() when completed != null:
return completed(_that);case PreviewCleanupEvent_Cancelled() when cancelled != null:
return cancelled(_that);case PreviewCleanupEvent_Failed() when failed != null:
return failed(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( PreviewCleanupEvent_Started value)  started,required TResult Function( PreviewCleanupEvent_Progress value)  progress,required TResult Function( PreviewCleanupEvent_Issue value)  issue,required TResult Function( PreviewCleanupEvent_Completed value)  completed,required TResult Function( PreviewCleanupEvent_Cancelled value)  cancelled,required TResult Function( PreviewCleanupEvent_Failed value)  failed,}){
final _that = this;
switch (_that) {
case PreviewCleanupEvent_Started():
return started(_that);case PreviewCleanupEvent_Progress():
return progress(_that);case PreviewCleanupEvent_Issue():
return issue(_that);case PreviewCleanupEvent_Completed():
return completed(_that);case PreviewCleanupEvent_Cancelled():
return cancelled(_that);case PreviewCleanupEvent_Failed():
return failed(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( PreviewCleanupEvent_Started value)?  started,TResult? Function( PreviewCleanupEvent_Progress value)?  progress,TResult? Function( PreviewCleanupEvent_Issue value)?  issue,TResult? Function( PreviewCleanupEvent_Completed value)?  completed,TResult? Function( PreviewCleanupEvent_Cancelled value)?  cancelled,TResult? Function( PreviewCleanupEvent_Failed value)?  failed,}){
final _that = this;
switch (_that) {
case PreviewCleanupEvent_Started() when started != null:
return started(_that);case PreviewCleanupEvent_Progress() when progress != null:
return progress(_that);case PreviewCleanupEvent_Issue() when issue != null:
return issue(_that);case PreviewCleanupEvent_Completed() when completed != null:
return completed(_that);case PreviewCleanupEvent_Cancelled() when cancelled != null:
return cancelled(_that);case PreviewCleanupEvent_Failed() when failed != null:
return failed(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String operationId,  BigInt totalFiles,  BigInt totalBytes)?  started,TResult Function( String operationId,  BigInt processedFiles,  BigInt removedFiles,  BigInt removedBytes,  BigInt issueCount,  BigInt totalFiles,  BigInt totalBytes)?  progress,TResult Function( String operationId,  ScanIssue issue)?  issue,TResult Function( String operationId,  BigInt removedFiles,  BigInt removedBytes,  BigInt issueCount)?  completed,TResult Function( String operationId,  BigInt removedFiles,  BigInt removedBytes,  BigInt issueCount)?  cancelled,TResult Function( String operationId,  String code,  String message)?  failed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case PreviewCleanupEvent_Started() when started != null:
return started(_that.operationId,_that.totalFiles,_that.totalBytes);case PreviewCleanupEvent_Progress() when progress != null:
return progress(_that.operationId,_that.processedFiles,_that.removedFiles,_that.removedBytes,_that.issueCount,_that.totalFiles,_that.totalBytes);case PreviewCleanupEvent_Issue() when issue != null:
return issue(_that.operationId,_that.issue);case PreviewCleanupEvent_Completed() when completed != null:
return completed(_that.operationId,_that.removedFiles,_that.removedBytes,_that.issueCount);case PreviewCleanupEvent_Cancelled() when cancelled != null:
return cancelled(_that.operationId,_that.removedFiles,_that.removedBytes,_that.issueCount);case PreviewCleanupEvent_Failed() when failed != null:
return failed(_that.operationId,_that.code,_that.message);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String operationId,  BigInt totalFiles,  BigInt totalBytes)  started,required TResult Function( String operationId,  BigInt processedFiles,  BigInt removedFiles,  BigInt removedBytes,  BigInt issueCount,  BigInt totalFiles,  BigInt totalBytes)  progress,required TResult Function( String operationId,  ScanIssue issue)  issue,required TResult Function( String operationId,  BigInt removedFiles,  BigInt removedBytes,  BigInt issueCount)  completed,required TResult Function( String operationId,  BigInt removedFiles,  BigInt removedBytes,  BigInt issueCount)  cancelled,required TResult Function( String operationId,  String code,  String message)  failed,}) {final _that = this;
switch (_that) {
case PreviewCleanupEvent_Started():
return started(_that.operationId,_that.totalFiles,_that.totalBytes);case PreviewCleanupEvent_Progress():
return progress(_that.operationId,_that.processedFiles,_that.removedFiles,_that.removedBytes,_that.issueCount,_that.totalFiles,_that.totalBytes);case PreviewCleanupEvent_Issue():
return issue(_that.operationId,_that.issue);case PreviewCleanupEvent_Completed():
return completed(_that.operationId,_that.removedFiles,_that.removedBytes,_that.issueCount);case PreviewCleanupEvent_Cancelled():
return cancelled(_that.operationId,_that.removedFiles,_that.removedBytes,_that.issueCount);case PreviewCleanupEvent_Failed():
return failed(_that.operationId,_that.code,_that.message);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String operationId,  BigInt totalFiles,  BigInt totalBytes)?  started,TResult? Function( String operationId,  BigInt processedFiles,  BigInt removedFiles,  BigInt removedBytes,  BigInt issueCount,  BigInt totalFiles,  BigInt totalBytes)?  progress,TResult? Function( String operationId,  ScanIssue issue)?  issue,TResult? Function( String operationId,  BigInt removedFiles,  BigInt removedBytes,  BigInt issueCount)?  completed,TResult? Function( String operationId,  BigInt removedFiles,  BigInt removedBytes,  BigInt issueCount)?  cancelled,TResult? Function( String operationId,  String code,  String message)?  failed,}) {final _that = this;
switch (_that) {
case PreviewCleanupEvent_Started() when started != null:
return started(_that.operationId,_that.totalFiles,_that.totalBytes);case PreviewCleanupEvent_Progress() when progress != null:
return progress(_that.operationId,_that.processedFiles,_that.removedFiles,_that.removedBytes,_that.issueCount,_that.totalFiles,_that.totalBytes);case PreviewCleanupEvent_Issue() when issue != null:
return issue(_that.operationId,_that.issue);case PreviewCleanupEvent_Completed() when completed != null:
return completed(_that.operationId,_that.removedFiles,_that.removedBytes,_that.issueCount);case PreviewCleanupEvent_Cancelled() when cancelled != null:
return cancelled(_that.operationId,_that.removedFiles,_that.removedBytes,_that.issueCount);case PreviewCleanupEvent_Failed() when failed != null:
return failed(_that.operationId,_that.code,_that.message);case _:
  return null;

}
}

}

/// @nodoc


class PreviewCleanupEvent_Started extends PreviewCleanupEvent {
  const PreviewCleanupEvent_Started({required this.operationId, required this.totalFiles, required this.totalBytes}): super._();


@override final  String operationId;
 final  BigInt totalFiles;
 final  BigInt totalBytes;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PreviewCleanupEvent_StartedCopyWith<PreviewCleanupEvent_Started> get copyWith => _$PreviewCleanupEvent_StartedCopyWithImpl<PreviewCleanupEvent_Started>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PreviewCleanupEvent_Started&&(identical(other.operationId, operationId) || other.operationId == operationId)&&(identical(other.totalFiles, totalFiles) || other.totalFiles == totalFiles)&&(identical(other.totalBytes, totalBytes) || other.totalBytes == totalBytes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,operationId,totalFiles,totalBytes);
}

@override
String toString() {
    return 'PreviewCleanupEvent.started(operationId: $operationId, totalFiles: $totalFiles, totalBytes: $totalBytes)';
}


}

/// @nodoc
abstract mixin class $PreviewCleanupEvent_StartedCopyWith<$Res> implements $PreviewCleanupEventCopyWith<$Res> {
  factory $PreviewCleanupEvent_StartedCopyWith(PreviewCleanupEvent_Started value, $Res Function(PreviewCleanupEvent_Started) _then) = _$PreviewCleanupEvent_StartedCopyWithImpl;
@override @useResult
$Res call({
 String operationId, BigInt totalFiles, BigInt totalBytes
});




}
/// @nodoc
class _$PreviewCleanupEvent_StartedCopyWithImpl<$Res>
    implements $PreviewCleanupEvent_StartedCopyWith<$Res> {
  _$PreviewCleanupEvent_StartedCopyWithImpl(this._self, this._then);

  final PreviewCleanupEvent_Started _self;
  final $Res Function(PreviewCleanupEvent_Started) _then;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? operationId = null,Object? totalFiles = null,Object? totalBytes = null,}) {
  return _then(PreviewCleanupEvent_Started(
operationId: null == operationId ? _self.operationId : operationId // ignore: cast_nullable_to_non_nullable
as String,totalFiles: null == totalFiles ? _self.totalFiles : totalFiles // ignore: cast_nullable_to_non_nullable
as BigInt,totalBytes: null == totalBytes ? _self.totalBytes : totalBytes // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class PreviewCleanupEvent_Progress extends PreviewCleanupEvent {
  const PreviewCleanupEvent_Progress({required this.operationId, required this.processedFiles, required this.removedFiles, required this.removedBytes, required this.issueCount, required this.totalFiles, required this.totalBytes}): super._();


@override final  String operationId;
 final  BigInt processedFiles;
 final  BigInt removedFiles;
 final  BigInt removedBytes;
 final  BigInt issueCount;
 final  BigInt totalFiles;
 final  BigInt totalBytes;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PreviewCleanupEvent_ProgressCopyWith<PreviewCleanupEvent_Progress> get copyWith => _$PreviewCleanupEvent_ProgressCopyWithImpl<PreviewCleanupEvent_Progress>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PreviewCleanupEvent_Progress&&(identical(other.operationId, operationId) || other.operationId == operationId)&&(identical(other.processedFiles, processedFiles) || other.processedFiles == processedFiles)&&(identical(other.removedFiles, removedFiles) || other.removedFiles == removedFiles)&&(identical(other.removedBytes, removedBytes) || other.removedBytes == removedBytes)&&(identical(other.issueCount, issueCount) || other.issueCount == issueCount)&&(identical(other.totalFiles, totalFiles) || other.totalFiles == totalFiles)&&(identical(other.totalBytes, totalBytes) || other.totalBytes == totalBytes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,operationId,processedFiles,removedFiles,removedBytes,issueCount,totalFiles,totalBytes);
}

@override
String toString() {
    return 'PreviewCleanupEvent.progress(operationId: $operationId, processedFiles: $processedFiles, removedFiles: $removedFiles, removedBytes: $removedBytes, issueCount: $issueCount, totalFiles: $totalFiles, totalBytes: $totalBytes)';
}


}

/// @nodoc
abstract mixin class $PreviewCleanupEvent_ProgressCopyWith<$Res> implements $PreviewCleanupEventCopyWith<$Res> {
  factory $PreviewCleanupEvent_ProgressCopyWith(PreviewCleanupEvent_Progress value, $Res Function(PreviewCleanupEvent_Progress) _then) = _$PreviewCleanupEvent_ProgressCopyWithImpl;
@override @useResult
$Res call({
 String operationId, BigInt processedFiles, BigInt removedFiles, BigInt removedBytes, BigInt issueCount, BigInt totalFiles, BigInt totalBytes
});




}
/// @nodoc
class _$PreviewCleanupEvent_ProgressCopyWithImpl<$Res>
    implements $PreviewCleanupEvent_ProgressCopyWith<$Res> {
  _$PreviewCleanupEvent_ProgressCopyWithImpl(this._self, this._then);

  final PreviewCleanupEvent_Progress _self;
  final $Res Function(PreviewCleanupEvent_Progress) _then;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? operationId = null,Object? processedFiles = null,Object? removedFiles = null,Object? removedBytes = null,Object? issueCount = null,Object? totalFiles = null,Object? totalBytes = null,}) {
  return _then(PreviewCleanupEvent_Progress(
operationId: null == operationId ? _self.operationId : operationId // ignore: cast_nullable_to_non_nullable
as String,processedFiles: null == processedFiles ? _self.processedFiles : processedFiles // ignore: cast_nullable_to_non_nullable
as BigInt,removedFiles: null == removedFiles ? _self.removedFiles : removedFiles // ignore: cast_nullable_to_non_nullable
as BigInt,removedBytes: null == removedBytes ? _self.removedBytes : removedBytes // ignore: cast_nullable_to_non_nullable
as BigInt,issueCount: null == issueCount ? _self.issueCount : issueCount // ignore: cast_nullable_to_non_nullable
as BigInt,totalFiles: null == totalFiles ? _self.totalFiles : totalFiles // ignore: cast_nullable_to_non_nullable
as BigInt,totalBytes: null == totalBytes ? _self.totalBytes : totalBytes // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class PreviewCleanupEvent_Issue extends PreviewCleanupEvent {
  const PreviewCleanupEvent_Issue({required this.operationId, required this.issue}): super._();


@override final  String operationId;
 final  ScanIssue issue;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PreviewCleanupEvent_IssueCopyWith<PreviewCleanupEvent_Issue> get copyWith => _$PreviewCleanupEvent_IssueCopyWithImpl<PreviewCleanupEvent_Issue>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PreviewCleanupEvent_Issue&&(identical(other.operationId, operationId) || other.operationId == operationId)&&(identical(other.issue, issue) || other.issue == issue));
}


@override
int get hashCode {
    return Object.hash(runtimeType,operationId,issue);
}

@override
String toString() {
    return 'PreviewCleanupEvent.issue(operationId: $operationId, issue: $issue)';
}


}

/// @nodoc
abstract mixin class $PreviewCleanupEvent_IssueCopyWith<$Res> implements $PreviewCleanupEventCopyWith<$Res> {
  factory $PreviewCleanupEvent_IssueCopyWith(PreviewCleanupEvent_Issue value, $Res Function(PreviewCleanupEvent_Issue) _then) = _$PreviewCleanupEvent_IssueCopyWithImpl;
@override @useResult
$Res call({
 String operationId, ScanIssue issue
});




}
/// @nodoc
class _$PreviewCleanupEvent_IssueCopyWithImpl<$Res>
    implements $PreviewCleanupEvent_IssueCopyWith<$Res> {
  _$PreviewCleanupEvent_IssueCopyWithImpl(this._self, this._then);

  final PreviewCleanupEvent_Issue _self;
  final $Res Function(PreviewCleanupEvent_Issue) _then;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? operationId = null,Object? issue = null,}) {
  return _then(PreviewCleanupEvent_Issue(
operationId: null == operationId ? _self.operationId : operationId // ignore: cast_nullable_to_non_nullable
as String,issue: null == issue ? _self.issue : issue // ignore: cast_nullable_to_non_nullable
as ScanIssue,
  ));
}


}

/// @nodoc


class PreviewCleanupEvent_Completed extends PreviewCleanupEvent {
  const PreviewCleanupEvent_Completed({required this.operationId, required this.removedFiles, required this.removedBytes, required this.issueCount}): super._();


@override final  String operationId;
 final  BigInt removedFiles;
 final  BigInt removedBytes;
 final  BigInt issueCount;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PreviewCleanupEvent_CompletedCopyWith<PreviewCleanupEvent_Completed> get copyWith => _$PreviewCleanupEvent_CompletedCopyWithImpl<PreviewCleanupEvent_Completed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PreviewCleanupEvent_Completed&&(identical(other.operationId, operationId) || other.operationId == operationId)&&(identical(other.removedFiles, removedFiles) || other.removedFiles == removedFiles)&&(identical(other.removedBytes, removedBytes) || other.removedBytes == removedBytes)&&(identical(other.issueCount, issueCount) || other.issueCount == issueCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,operationId,removedFiles,removedBytes,issueCount);
}

@override
String toString() {
    return 'PreviewCleanupEvent.completed(operationId: $operationId, removedFiles: $removedFiles, removedBytes: $removedBytes, issueCount: $issueCount)';
}


}

/// @nodoc
abstract mixin class $PreviewCleanupEvent_CompletedCopyWith<$Res> implements $PreviewCleanupEventCopyWith<$Res> {
  factory $PreviewCleanupEvent_CompletedCopyWith(PreviewCleanupEvent_Completed value, $Res Function(PreviewCleanupEvent_Completed) _then) = _$PreviewCleanupEvent_CompletedCopyWithImpl;
@override @useResult
$Res call({
 String operationId, BigInt removedFiles, BigInt removedBytes, BigInt issueCount
});




}
/// @nodoc
class _$PreviewCleanupEvent_CompletedCopyWithImpl<$Res>
    implements $PreviewCleanupEvent_CompletedCopyWith<$Res> {
  _$PreviewCleanupEvent_CompletedCopyWithImpl(this._self, this._then);

  final PreviewCleanupEvent_Completed _self;
  final $Res Function(PreviewCleanupEvent_Completed) _then;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? operationId = null,Object? removedFiles = null,Object? removedBytes = null,Object? issueCount = null,}) {
  return _then(PreviewCleanupEvent_Completed(
operationId: null == operationId ? _self.operationId : operationId // ignore: cast_nullable_to_non_nullable
as String,removedFiles: null == removedFiles ? _self.removedFiles : removedFiles // ignore: cast_nullable_to_non_nullable
as BigInt,removedBytes: null == removedBytes ? _self.removedBytes : removedBytes // ignore: cast_nullable_to_non_nullable
as BigInt,issueCount: null == issueCount ? _self.issueCount : issueCount // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class PreviewCleanupEvent_Cancelled extends PreviewCleanupEvent {
  const PreviewCleanupEvent_Cancelled({required this.operationId, required this.removedFiles, required this.removedBytes, required this.issueCount}): super._();


@override final  String operationId;
 final  BigInt removedFiles;
 final  BigInt removedBytes;
 final  BigInt issueCount;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PreviewCleanupEvent_CancelledCopyWith<PreviewCleanupEvent_Cancelled> get copyWith => _$PreviewCleanupEvent_CancelledCopyWithImpl<PreviewCleanupEvent_Cancelled>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PreviewCleanupEvent_Cancelled&&(identical(other.operationId, operationId) || other.operationId == operationId)&&(identical(other.removedFiles, removedFiles) || other.removedFiles == removedFiles)&&(identical(other.removedBytes, removedBytes) || other.removedBytes == removedBytes)&&(identical(other.issueCount, issueCount) || other.issueCount == issueCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,operationId,removedFiles,removedBytes,issueCount);
}

@override
String toString() {
    return 'PreviewCleanupEvent.cancelled(operationId: $operationId, removedFiles: $removedFiles, removedBytes: $removedBytes, issueCount: $issueCount)';
}


}

/// @nodoc
abstract mixin class $PreviewCleanupEvent_CancelledCopyWith<$Res> implements $PreviewCleanupEventCopyWith<$Res> {
  factory $PreviewCleanupEvent_CancelledCopyWith(PreviewCleanupEvent_Cancelled value, $Res Function(PreviewCleanupEvent_Cancelled) _then) = _$PreviewCleanupEvent_CancelledCopyWithImpl;
@override @useResult
$Res call({
 String operationId, BigInt removedFiles, BigInt removedBytes, BigInt issueCount
});




}
/// @nodoc
class _$PreviewCleanupEvent_CancelledCopyWithImpl<$Res>
    implements $PreviewCleanupEvent_CancelledCopyWith<$Res> {
  _$PreviewCleanupEvent_CancelledCopyWithImpl(this._self, this._then);

  final PreviewCleanupEvent_Cancelled _self;
  final $Res Function(PreviewCleanupEvent_Cancelled) _then;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? operationId = null,Object? removedFiles = null,Object? removedBytes = null,Object? issueCount = null,}) {
  return _then(PreviewCleanupEvent_Cancelled(
operationId: null == operationId ? _self.operationId : operationId // ignore: cast_nullable_to_non_nullable
as String,removedFiles: null == removedFiles ? _self.removedFiles : removedFiles // ignore: cast_nullable_to_non_nullable
as BigInt,removedBytes: null == removedBytes ? _self.removedBytes : removedBytes // ignore: cast_nullable_to_non_nullable
as BigInt,issueCount: null == issueCount ? _self.issueCount : issueCount // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class PreviewCleanupEvent_Failed extends PreviewCleanupEvent {
  const PreviewCleanupEvent_Failed({required this.operationId, required this.code, required this.message}): super._();


@override final  String operationId;
 final  String code;
 final  String message;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PreviewCleanupEvent_FailedCopyWith<PreviewCleanupEvent_Failed> get copyWith => _$PreviewCleanupEvent_FailedCopyWithImpl<PreviewCleanupEvent_Failed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PreviewCleanupEvent_Failed&&(identical(other.operationId, operationId) || other.operationId == operationId)&&(identical(other.code, code) || other.code == code)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,operationId,code,message);
}

@override
String toString() {
    return 'PreviewCleanupEvent.failed(operationId: $operationId, code: $code, message: $message)';
}


}

/// @nodoc
abstract mixin class $PreviewCleanupEvent_FailedCopyWith<$Res> implements $PreviewCleanupEventCopyWith<$Res> {
  factory $PreviewCleanupEvent_FailedCopyWith(PreviewCleanupEvent_Failed value, $Res Function(PreviewCleanupEvent_Failed) _then) = _$PreviewCleanupEvent_FailedCopyWithImpl;
@override @useResult
$Res call({
 String operationId, String code, String message
});




}
/// @nodoc
class _$PreviewCleanupEvent_FailedCopyWithImpl<$Res>
    implements $PreviewCleanupEvent_FailedCopyWith<$Res> {
  _$PreviewCleanupEvent_FailedCopyWithImpl(this._self, this._then);

  final PreviewCleanupEvent_Failed _self;
  final $Res Function(PreviewCleanupEvent_Failed) _then;

/// Create a copy of PreviewCleanupEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? operationId = null,Object? code = null,Object? message = null,}) {
  return _then(PreviewCleanupEvent_Failed(
operationId: null == operationId ? _self.operationId : operationId // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$ScanEvent {

 String get scanId;
/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanEventCopyWith<ScanEvent> get copyWith => _$ScanEventCopyWithImpl<ScanEvent>(this as ScanEvent, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ScanEvent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanEvent&&(identical(other.scanId, _this.scanId) || other.scanId == _this.scanId));
}


@override
int get hashCode {
  final _this = this as ScanEvent;
  return Object.hash(runtimeType,_this.scanId);
}

@override
String toString() {
  final _this = this as ScanEvent;
  return 'ScanEvent(scanId: ${_this.scanId})';
}


}

/// @nodoc
abstract mixin class $ScanEventCopyWith<$Res>  {
  factory $ScanEventCopyWith(ScanEvent value, $Res Function(ScanEvent) _then) = _$ScanEventCopyWithImpl;
@useResult
$Res call({
 String scanId
});




}
/// @nodoc
class _$ScanEventCopyWithImpl<$Res>
    implements $ScanEventCopyWith<$Res> {
  _$ScanEventCopyWithImpl(this._self, this._then);

  final ScanEvent _self;
  final $Res Function(ScanEvent) _then;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? scanId = null,}) {
  return _then(_self.copyWith(
scanId: null == scanId ? _self.scanId : scanId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ScanEvent].
extension ScanEventPatterns on ScanEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( ScanEvent_Started value)?  started,TResult Function( ScanEvent_Progress value)?  progress,TResult Function( ScanEvent_Finalizing value)?  finalizing,TResult Function( ScanEvent_AssetDiscovered value)?  assetDiscovered,TResult Function( ScanEvent_Issue value)?  issue,TResult Function( ScanEvent_Completed value)?  completed,TResult Function( ScanEvent_Cancelled value)?  cancelled,TResult Function( ScanEvent_Paused value)?  paused,TResult Function( ScanEvent_Stale value)?  stale,TResult Function( ScanEvent_Failed value)?  failed,TResult Function( ScanEvent_AlreadyCovered value)?  alreadyCovered,required TResult orElse(),}){
final _that = this;
switch (_that) {
case ScanEvent_Started() when started != null:
return started(_that);case ScanEvent_Progress() when progress != null:
return progress(_that);case ScanEvent_Finalizing() when finalizing != null:
return finalizing(_that);case ScanEvent_AssetDiscovered() when assetDiscovered != null:
return assetDiscovered(_that);case ScanEvent_Issue() when issue != null:
return issue(_that);case ScanEvent_Completed() when completed != null:
return completed(_that);case ScanEvent_Cancelled() when cancelled != null:
return cancelled(_that);case ScanEvent_Paused() when paused != null:
return paused(_that);case ScanEvent_Stale() when stale != null:
return stale(_that);case ScanEvent_Failed() when failed != null:
return failed(_that);case ScanEvent_AlreadyCovered() when alreadyCovered != null:
return alreadyCovered(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( ScanEvent_Started value)  started,required TResult Function( ScanEvent_Progress value)  progress,required TResult Function( ScanEvent_Finalizing value)  finalizing,required TResult Function( ScanEvent_AssetDiscovered value)  assetDiscovered,required TResult Function( ScanEvent_Issue value)  issue,required TResult Function( ScanEvent_Completed value)  completed,required TResult Function( ScanEvent_Cancelled value)  cancelled,required TResult Function( ScanEvent_Paused value)  paused,required TResult Function( ScanEvent_Stale value)  stale,required TResult Function( ScanEvent_Failed value)  failed,required TResult Function( ScanEvent_AlreadyCovered value)  alreadyCovered,}){
final _that = this;
switch (_that) {
case ScanEvent_Started():
return started(_that);case ScanEvent_Progress():
return progress(_that);case ScanEvent_Finalizing():
return finalizing(_that);case ScanEvent_AssetDiscovered():
return assetDiscovered(_that);case ScanEvent_Issue():
return issue(_that);case ScanEvent_Completed():
return completed(_that);case ScanEvent_Cancelled():
return cancelled(_that);case ScanEvent_Paused():
return paused(_that);case ScanEvent_Stale():
return stale(_that);case ScanEvent_Failed():
return failed(_that);case ScanEvent_AlreadyCovered():
return alreadyCovered(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( ScanEvent_Started value)?  started,TResult? Function( ScanEvent_Progress value)?  progress,TResult? Function( ScanEvent_Finalizing value)?  finalizing,TResult? Function( ScanEvent_AssetDiscovered value)?  assetDiscovered,TResult? Function( ScanEvent_Issue value)?  issue,TResult? Function( ScanEvent_Completed value)?  completed,TResult? Function( ScanEvent_Cancelled value)?  cancelled,TResult? Function( ScanEvent_Paused value)?  paused,TResult? Function( ScanEvent_Stale value)?  stale,TResult? Function( ScanEvent_Failed value)?  failed,TResult? Function( ScanEvent_AlreadyCovered value)?  alreadyCovered,}){
final _that = this;
switch (_that) {
case ScanEvent_Started() when started != null:
return started(_that);case ScanEvent_Progress() when progress != null:
return progress(_that);case ScanEvent_Finalizing() when finalizing != null:
return finalizing(_that);case ScanEvent_AssetDiscovered() when assetDiscovered != null:
return assetDiscovered(_that);case ScanEvent_Issue() when issue != null:
return issue(_that);case ScanEvent_Completed() when completed != null:
return completed(_that);case ScanEvent_Cancelled() when cancelled != null:
return cancelled(_that);case ScanEvent_Paused() when paused != null:
return paused(_that);case ScanEvent_Stale() when stale != null:
return stale(_that);case ScanEvent_Failed() when failed != null:
return failed(_that);case ScanEvent_AlreadyCovered() when alreadyCovered != null:
return alreadyCovered(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String scanId,  String rootPath,  int? itemLimit,  int? entryLimit)?  started,TResult Function( String scanId,  BigInt visitedEntries,  BigInt acceptedItems,  BigInt issueCount)?  progress,TResult Function( String scanId,  BigInt validatedItems,  BigInt totalItems,  BigInt visitedEntries,  BigInt acceptedItems,  BigInt issueCount)?  finalizing,TResult Function( String scanId,  AssetLocationView asset)?  assetDiscovered,TResult Function( String scanId,  ScanIssue issue)?  issue,TResult Function( String scanId,  String rootId,  BigInt assetCount,  BigInt issueCount,  String catalogPath,  bool wasLimited,  List<ConsolidatedLibraryRoot> consolidatedRoots)?  completed,TResult Function( String scanId,  BigInt acceptedItems,  BigInt issueCount)?  cancelled,TResult Function( String scanId,  BigInt visitedEntries,  BigInt acceptedItems,  BigInt issueCount)?  paused,TResult Function( String scanId,  BigInt acceptedItems,  BigInt issueCount)?  stale,TResult Function( String scanId,  String code,  String message)?  failed,TResult Function( String scanId,  String rootId,  String relativePath)?  alreadyCovered,required TResult orElse(),}) {final _that = this;
switch (_that) {
case ScanEvent_Started() when started != null:
return started(_that.scanId,_that.rootPath,_that.itemLimit,_that.entryLimit);case ScanEvent_Progress() when progress != null:
return progress(_that.scanId,_that.visitedEntries,_that.acceptedItems,_that.issueCount);case ScanEvent_Finalizing() when finalizing != null:
return finalizing(_that.scanId,_that.validatedItems,_that.totalItems,_that.visitedEntries,_that.acceptedItems,_that.issueCount);case ScanEvent_AssetDiscovered() when assetDiscovered != null:
return assetDiscovered(_that.scanId,_that.asset);case ScanEvent_Issue() when issue != null:
return issue(_that.scanId,_that.issue);case ScanEvent_Completed() when completed != null:
return completed(_that.scanId,_that.rootId,_that.assetCount,_that.issueCount,_that.catalogPath,_that.wasLimited,_that.consolidatedRoots);case ScanEvent_Cancelled() when cancelled != null:
return cancelled(_that.scanId,_that.acceptedItems,_that.issueCount);case ScanEvent_Paused() when paused != null:
return paused(_that.scanId,_that.visitedEntries,_that.acceptedItems,_that.issueCount);case ScanEvent_Stale() when stale != null:
return stale(_that.scanId,_that.acceptedItems,_that.issueCount);case ScanEvent_Failed() when failed != null:
return failed(_that.scanId,_that.code,_that.message);case ScanEvent_AlreadyCovered() when alreadyCovered != null:
return alreadyCovered(_that.scanId,_that.rootId,_that.relativePath);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String scanId,  String rootPath,  int? itemLimit,  int? entryLimit)  started,required TResult Function( String scanId,  BigInt visitedEntries,  BigInt acceptedItems,  BigInt issueCount)  progress,required TResult Function( String scanId,  BigInt validatedItems,  BigInt totalItems,  BigInt visitedEntries,  BigInt acceptedItems,  BigInt issueCount)  finalizing,required TResult Function( String scanId,  AssetLocationView asset)  assetDiscovered,required TResult Function( String scanId,  ScanIssue issue)  issue,required TResult Function( String scanId,  String rootId,  BigInt assetCount,  BigInt issueCount,  String catalogPath,  bool wasLimited,  List<ConsolidatedLibraryRoot> consolidatedRoots)  completed,required TResult Function( String scanId,  BigInt acceptedItems,  BigInt issueCount)  cancelled,required TResult Function( String scanId,  BigInt visitedEntries,  BigInt acceptedItems,  BigInt issueCount)  paused,required TResult Function( String scanId,  BigInt acceptedItems,  BigInt issueCount)  stale,required TResult Function( String scanId,  String code,  String message)  failed,required TResult Function( String scanId,  String rootId,  String relativePath)  alreadyCovered,}) {final _that = this;
switch (_that) {
case ScanEvent_Started():
return started(_that.scanId,_that.rootPath,_that.itemLimit,_that.entryLimit);case ScanEvent_Progress():
return progress(_that.scanId,_that.visitedEntries,_that.acceptedItems,_that.issueCount);case ScanEvent_Finalizing():
return finalizing(_that.scanId,_that.validatedItems,_that.totalItems,_that.visitedEntries,_that.acceptedItems,_that.issueCount);case ScanEvent_AssetDiscovered():
return assetDiscovered(_that.scanId,_that.asset);case ScanEvent_Issue():
return issue(_that.scanId,_that.issue);case ScanEvent_Completed():
return completed(_that.scanId,_that.rootId,_that.assetCount,_that.issueCount,_that.catalogPath,_that.wasLimited,_that.consolidatedRoots);case ScanEvent_Cancelled():
return cancelled(_that.scanId,_that.acceptedItems,_that.issueCount);case ScanEvent_Paused():
return paused(_that.scanId,_that.visitedEntries,_that.acceptedItems,_that.issueCount);case ScanEvent_Stale():
return stale(_that.scanId,_that.acceptedItems,_that.issueCount);case ScanEvent_Failed():
return failed(_that.scanId,_that.code,_that.message);case ScanEvent_AlreadyCovered():
return alreadyCovered(_that.scanId,_that.rootId,_that.relativePath);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String scanId,  String rootPath,  int? itemLimit,  int? entryLimit)?  started,TResult? Function( String scanId,  BigInt visitedEntries,  BigInt acceptedItems,  BigInt issueCount)?  progress,TResult? Function( String scanId,  BigInt validatedItems,  BigInt totalItems,  BigInt visitedEntries,  BigInt acceptedItems,  BigInt issueCount)?  finalizing,TResult? Function( String scanId,  AssetLocationView asset)?  assetDiscovered,TResult? Function( String scanId,  ScanIssue issue)?  issue,TResult? Function( String scanId,  String rootId,  BigInt assetCount,  BigInt issueCount,  String catalogPath,  bool wasLimited,  List<ConsolidatedLibraryRoot> consolidatedRoots)?  completed,TResult? Function( String scanId,  BigInt acceptedItems,  BigInt issueCount)?  cancelled,TResult? Function( String scanId,  BigInt visitedEntries,  BigInt acceptedItems,  BigInt issueCount)?  paused,TResult? Function( String scanId,  BigInt acceptedItems,  BigInt issueCount)?  stale,TResult? Function( String scanId,  String code,  String message)?  failed,TResult? Function( String scanId,  String rootId,  String relativePath)?  alreadyCovered,}) {final _that = this;
switch (_that) {
case ScanEvent_Started() when started != null:
return started(_that.scanId,_that.rootPath,_that.itemLimit,_that.entryLimit);case ScanEvent_Progress() when progress != null:
return progress(_that.scanId,_that.visitedEntries,_that.acceptedItems,_that.issueCount);case ScanEvent_Finalizing() when finalizing != null:
return finalizing(_that.scanId,_that.validatedItems,_that.totalItems,_that.visitedEntries,_that.acceptedItems,_that.issueCount);case ScanEvent_AssetDiscovered() when assetDiscovered != null:
return assetDiscovered(_that.scanId,_that.asset);case ScanEvent_Issue() when issue != null:
return issue(_that.scanId,_that.issue);case ScanEvent_Completed() when completed != null:
return completed(_that.scanId,_that.rootId,_that.assetCount,_that.issueCount,_that.catalogPath,_that.wasLimited,_that.consolidatedRoots);case ScanEvent_Cancelled() when cancelled != null:
return cancelled(_that.scanId,_that.acceptedItems,_that.issueCount);case ScanEvent_Paused() when paused != null:
return paused(_that.scanId,_that.visitedEntries,_that.acceptedItems,_that.issueCount);case ScanEvent_Stale() when stale != null:
return stale(_that.scanId,_that.acceptedItems,_that.issueCount);case ScanEvent_Failed() when failed != null:
return failed(_that.scanId,_that.code,_that.message);case ScanEvent_AlreadyCovered() when alreadyCovered != null:
return alreadyCovered(_that.scanId,_that.rootId,_that.relativePath);case _:
  return null;

}
}

}

/// @nodoc


class ScanEvent_Started extends ScanEvent {
  const ScanEvent_Started({required this.scanId, required this.rootPath, this.itemLimit, this.entryLimit}): super._();


@override final  String scanId;
 final  String rootPath;
 final  int? itemLimit;
 final  int? entryLimit;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanEvent_StartedCopyWith<ScanEvent_Started> get copyWith => _$ScanEvent_StartedCopyWithImpl<ScanEvent_Started>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanEvent_Started&&(identical(other.scanId, scanId) || other.scanId == scanId)&&(identical(other.rootPath, rootPath) || other.rootPath == rootPath)&&(identical(other.itemLimit, itemLimit) || other.itemLimit == itemLimit)&&(identical(other.entryLimit, entryLimit) || other.entryLimit == entryLimit));
}


@override
int get hashCode {
    return Object.hash(runtimeType,scanId,rootPath,itemLimit,entryLimit);
}

@override
String toString() {
    return 'ScanEvent.started(scanId: $scanId, rootPath: $rootPath, itemLimit: $itemLimit, entryLimit: $entryLimit)';
}


}

/// @nodoc
abstract mixin class $ScanEvent_StartedCopyWith<$Res> implements $ScanEventCopyWith<$Res> {
  factory $ScanEvent_StartedCopyWith(ScanEvent_Started value, $Res Function(ScanEvent_Started) _then) = _$ScanEvent_StartedCopyWithImpl;
@override @useResult
$Res call({
 String scanId, String rootPath, int? itemLimit, int? entryLimit
});




}
/// @nodoc
class _$ScanEvent_StartedCopyWithImpl<$Res>
    implements $ScanEvent_StartedCopyWith<$Res> {
  _$ScanEvent_StartedCopyWithImpl(this._self, this._then);

  final ScanEvent_Started _self;
  final $Res Function(ScanEvent_Started) _then;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? scanId = null,Object? rootPath = null,Object? itemLimit = freezed,Object? entryLimit = freezed,}) {
  return _then(ScanEvent_Started(
scanId: null == scanId ? _self.scanId : scanId // ignore: cast_nullable_to_non_nullable
as String,rootPath: null == rootPath ? _self.rootPath : rootPath // ignore: cast_nullable_to_non_nullable
as String,itemLimit: freezed == itemLimit ? _self.itemLimit : itemLimit // ignore: cast_nullable_to_non_nullable
as int?,entryLimit: freezed == entryLimit ? _self.entryLimit : entryLimit // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

/// @nodoc


class ScanEvent_Progress extends ScanEvent {
  const ScanEvent_Progress({required this.scanId, required this.visitedEntries, required this.acceptedItems, required this.issueCount}): super._();


@override final  String scanId;
 final  BigInt visitedEntries;
 final  BigInt acceptedItems;
 final  BigInt issueCount;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanEvent_ProgressCopyWith<ScanEvent_Progress> get copyWith => _$ScanEvent_ProgressCopyWithImpl<ScanEvent_Progress>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanEvent_Progress&&(identical(other.scanId, scanId) || other.scanId == scanId)&&(identical(other.visitedEntries, visitedEntries) || other.visitedEntries == visitedEntries)&&(identical(other.acceptedItems, acceptedItems) || other.acceptedItems == acceptedItems)&&(identical(other.issueCount, issueCount) || other.issueCount == issueCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,scanId,visitedEntries,acceptedItems,issueCount);
}

@override
String toString() {
    return 'ScanEvent.progress(scanId: $scanId, visitedEntries: $visitedEntries, acceptedItems: $acceptedItems, issueCount: $issueCount)';
}


}

/// @nodoc
abstract mixin class $ScanEvent_ProgressCopyWith<$Res> implements $ScanEventCopyWith<$Res> {
  factory $ScanEvent_ProgressCopyWith(ScanEvent_Progress value, $Res Function(ScanEvent_Progress) _then) = _$ScanEvent_ProgressCopyWithImpl;
@override @useResult
$Res call({
 String scanId, BigInt visitedEntries, BigInt acceptedItems, BigInt issueCount
});




}
/// @nodoc
class _$ScanEvent_ProgressCopyWithImpl<$Res>
    implements $ScanEvent_ProgressCopyWith<$Res> {
  _$ScanEvent_ProgressCopyWithImpl(this._self, this._then);

  final ScanEvent_Progress _self;
  final $Res Function(ScanEvent_Progress) _then;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? scanId = null,Object? visitedEntries = null,Object? acceptedItems = null,Object? issueCount = null,}) {
  return _then(ScanEvent_Progress(
scanId: null == scanId ? _self.scanId : scanId // ignore: cast_nullable_to_non_nullable
as String,visitedEntries: null == visitedEntries ? _self.visitedEntries : visitedEntries // ignore: cast_nullable_to_non_nullable
as BigInt,acceptedItems: null == acceptedItems ? _self.acceptedItems : acceptedItems // ignore: cast_nullable_to_non_nullable
as BigInt,issueCount: null == issueCount ? _self.issueCount : issueCount // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class ScanEvent_Finalizing extends ScanEvent {
  const ScanEvent_Finalizing({required this.scanId, required this.validatedItems, required this.totalItems, required this.visitedEntries, required this.acceptedItems, required this.issueCount}): super._();


@override final  String scanId;
 final  BigInt validatedItems;
 final  BigInt totalItems;
 final  BigInt visitedEntries;
 final  BigInt acceptedItems;
 final  BigInt issueCount;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanEvent_FinalizingCopyWith<ScanEvent_Finalizing> get copyWith => _$ScanEvent_FinalizingCopyWithImpl<ScanEvent_Finalizing>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanEvent_Finalizing&&(identical(other.scanId, scanId) || other.scanId == scanId)&&(identical(other.validatedItems, validatedItems) || other.validatedItems == validatedItems)&&(identical(other.totalItems, totalItems) || other.totalItems == totalItems)&&(identical(other.visitedEntries, visitedEntries) || other.visitedEntries == visitedEntries)&&(identical(other.acceptedItems, acceptedItems) || other.acceptedItems == acceptedItems)&&(identical(other.issueCount, issueCount) || other.issueCount == issueCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,scanId,validatedItems,totalItems,visitedEntries,acceptedItems,issueCount);
}

@override
String toString() {
    return 'ScanEvent.finalizing(scanId: $scanId, validatedItems: $validatedItems, totalItems: $totalItems, visitedEntries: $visitedEntries, acceptedItems: $acceptedItems, issueCount: $issueCount)';
}


}

/// @nodoc
abstract mixin class $ScanEvent_FinalizingCopyWith<$Res> implements $ScanEventCopyWith<$Res> {
  factory $ScanEvent_FinalizingCopyWith(ScanEvent_Finalizing value, $Res Function(ScanEvent_Finalizing) _then) = _$ScanEvent_FinalizingCopyWithImpl;
@override @useResult
$Res call({
 String scanId, BigInt validatedItems, BigInt totalItems, BigInt visitedEntries, BigInt acceptedItems, BigInt issueCount
});




}
/// @nodoc
class _$ScanEvent_FinalizingCopyWithImpl<$Res>
    implements $ScanEvent_FinalizingCopyWith<$Res> {
  _$ScanEvent_FinalizingCopyWithImpl(this._self, this._then);

  final ScanEvent_Finalizing _self;
  final $Res Function(ScanEvent_Finalizing) _then;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? scanId = null,Object? validatedItems = null,Object? totalItems = null,Object? visitedEntries = null,Object? acceptedItems = null,Object? issueCount = null,}) {
  return _then(ScanEvent_Finalizing(
scanId: null == scanId ? _self.scanId : scanId // ignore: cast_nullable_to_non_nullable
as String,validatedItems: null == validatedItems ? _self.validatedItems : validatedItems // ignore: cast_nullable_to_non_nullable
as BigInt,totalItems: null == totalItems ? _self.totalItems : totalItems // ignore: cast_nullable_to_non_nullable
as BigInt,visitedEntries: null == visitedEntries ? _self.visitedEntries : visitedEntries // ignore: cast_nullable_to_non_nullable
as BigInt,acceptedItems: null == acceptedItems ? _self.acceptedItems : acceptedItems // ignore: cast_nullable_to_non_nullable
as BigInt,issueCount: null == issueCount ? _self.issueCount : issueCount // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class ScanEvent_AssetDiscovered extends ScanEvent {
  const ScanEvent_AssetDiscovered({required this.scanId, required this.asset}): super._();


@override final  String scanId;
 final  AssetLocationView asset;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanEvent_AssetDiscoveredCopyWith<ScanEvent_AssetDiscovered> get copyWith => _$ScanEvent_AssetDiscoveredCopyWithImpl<ScanEvent_AssetDiscovered>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanEvent_AssetDiscovered&&(identical(other.scanId, scanId) || other.scanId == scanId)&&(identical(other.asset, asset) || other.asset == asset));
}


@override
int get hashCode {
    return Object.hash(runtimeType,scanId,asset);
}

@override
String toString() {
    return 'ScanEvent.assetDiscovered(scanId: $scanId, asset: $asset)';
}


}

/// @nodoc
abstract mixin class $ScanEvent_AssetDiscoveredCopyWith<$Res> implements $ScanEventCopyWith<$Res> {
  factory $ScanEvent_AssetDiscoveredCopyWith(ScanEvent_AssetDiscovered value, $Res Function(ScanEvent_AssetDiscovered) _then) = _$ScanEvent_AssetDiscoveredCopyWithImpl;
@override @useResult
$Res call({
 String scanId, AssetLocationView asset
});




}
/// @nodoc
class _$ScanEvent_AssetDiscoveredCopyWithImpl<$Res>
    implements $ScanEvent_AssetDiscoveredCopyWith<$Res> {
  _$ScanEvent_AssetDiscoveredCopyWithImpl(this._self, this._then);

  final ScanEvent_AssetDiscovered _self;
  final $Res Function(ScanEvent_AssetDiscovered) _then;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? scanId = null,Object? asset = null,}) {
  return _then(ScanEvent_AssetDiscovered(
scanId: null == scanId ? _self.scanId : scanId // ignore: cast_nullable_to_non_nullable
as String,asset: null == asset ? _self.asset : asset // ignore: cast_nullable_to_non_nullable
as AssetLocationView,
  ));
}


}

/// @nodoc


class ScanEvent_Issue extends ScanEvent {
  const ScanEvent_Issue({required this.scanId, required this.issue}): super._();


@override final  String scanId;
 final  ScanIssue issue;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanEvent_IssueCopyWith<ScanEvent_Issue> get copyWith => _$ScanEvent_IssueCopyWithImpl<ScanEvent_Issue>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanEvent_Issue&&(identical(other.scanId, scanId) || other.scanId == scanId)&&(identical(other.issue, issue) || other.issue == issue));
}


@override
int get hashCode {
    return Object.hash(runtimeType,scanId,issue);
}

@override
String toString() {
    return 'ScanEvent.issue(scanId: $scanId, issue: $issue)';
}


}

/// @nodoc
abstract mixin class $ScanEvent_IssueCopyWith<$Res> implements $ScanEventCopyWith<$Res> {
  factory $ScanEvent_IssueCopyWith(ScanEvent_Issue value, $Res Function(ScanEvent_Issue) _then) = _$ScanEvent_IssueCopyWithImpl;
@override @useResult
$Res call({
 String scanId, ScanIssue issue
});




}
/// @nodoc
class _$ScanEvent_IssueCopyWithImpl<$Res>
    implements $ScanEvent_IssueCopyWith<$Res> {
  _$ScanEvent_IssueCopyWithImpl(this._self, this._then);

  final ScanEvent_Issue _self;
  final $Res Function(ScanEvent_Issue) _then;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? scanId = null,Object? issue = null,}) {
  return _then(ScanEvent_Issue(
scanId: null == scanId ? _self.scanId : scanId // ignore: cast_nullable_to_non_nullable
as String,issue: null == issue ? _self.issue : issue // ignore: cast_nullable_to_non_nullable
as ScanIssue,
  ));
}


}

/// @nodoc


class ScanEvent_Completed extends ScanEvent {
  const ScanEvent_Completed({required this.scanId, required this.rootId, required this.assetCount, required this.issueCount, required this.catalogPath, required this.wasLimited, required  List<ConsolidatedLibraryRoot> consolidatedRoots}): _consolidatedRoots = consolidatedRoots,super._();


@override final  String scanId;
 final  String rootId;
 final  BigInt assetCount;
 final  BigInt issueCount;
 final  String catalogPath;
 final  bool wasLimited;
 final  List<ConsolidatedLibraryRoot> _consolidatedRoots;
 List<ConsolidatedLibraryRoot> get consolidatedRoots {
  if (_consolidatedRoots is EqualUnmodifiableListView) return _consolidatedRoots;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_consolidatedRoots);
}


/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanEvent_CompletedCopyWith<ScanEvent_Completed> get copyWith => _$ScanEvent_CompletedCopyWithImpl<ScanEvent_Completed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanEvent_Completed&&(identical(other.scanId, scanId) || other.scanId == scanId)&&(identical(other.rootId, rootId) || other.rootId == rootId)&&(identical(other.assetCount, assetCount) || other.assetCount == assetCount)&&(identical(other.issueCount, issueCount) || other.issueCount == issueCount)&&(identical(other.catalogPath, catalogPath) || other.catalogPath == catalogPath)&&(identical(other.wasLimited, wasLimited) || other.wasLimited == wasLimited)&&const DeepCollectionEquality().equals(other.consolidatedRoots, _consolidatedRoots));
}


@override
int get hashCode {
    return Object.hash(runtimeType,scanId,rootId,assetCount,issueCount,catalogPath,wasLimited,const DeepCollectionEquality().hash(_consolidatedRoots));
}

@override
String toString() {
    return 'ScanEvent.completed(scanId: $scanId, rootId: $rootId, assetCount: $assetCount, issueCount: $issueCount, catalogPath: $catalogPath, wasLimited: $wasLimited, consolidatedRoots: $consolidatedRoots)';
}


}

/// @nodoc
abstract mixin class $ScanEvent_CompletedCopyWith<$Res> implements $ScanEventCopyWith<$Res> {
  factory $ScanEvent_CompletedCopyWith(ScanEvent_Completed value, $Res Function(ScanEvent_Completed) _then) = _$ScanEvent_CompletedCopyWithImpl;
@override @useResult
$Res call({
 String scanId, String rootId, BigInt assetCount, BigInt issueCount, String catalogPath, bool wasLimited, List<ConsolidatedLibraryRoot> consolidatedRoots
});




}
/// @nodoc
class _$ScanEvent_CompletedCopyWithImpl<$Res>
    implements $ScanEvent_CompletedCopyWith<$Res> {
  _$ScanEvent_CompletedCopyWithImpl(this._self, this._then);

  final ScanEvent_Completed _self;
  final $Res Function(ScanEvent_Completed) _then;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? scanId = null,Object? rootId = null,Object? assetCount = null,Object? issueCount = null,Object? catalogPath = null,Object? wasLimited = null,Object? consolidatedRoots = null,}) {
  return _then(ScanEvent_Completed(
scanId: null == scanId ? _self.scanId : scanId // ignore: cast_nullable_to_non_nullable
as String,rootId: null == rootId ? _self.rootId : rootId // ignore: cast_nullable_to_non_nullable
as String,assetCount: null == assetCount ? _self.assetCount : assetCount // ignore: cast_nullable_to_non_nullable
as BigInt,issueCount: null == issueCount ? _self.issueCount : issueCount // ignore: cast_nullable_to_non_nullable
as BigInt,catalogPath: null == catalogPath ? _self.catalogPath : catalogPath // ignore: cast_nullable_to_non_nullable
as String,wasLimited: null == wasLimited ? _self.wasLimited : wasLimited // ignore: cast_nullable_to_non_nullable
as bool,consolidatedRoots: null == consolidatedRoots ? _self._consolidatedRoots : consolidatedRoots // ignore: cast_nullable_to_non_nullable
as List<ConsolidatedLibraryRoot>,
  ));
}


}

/// @nodoc


class ScanEvent_Cancelled extends ScanEvent {
  const ScanEvent_Cancelled({required this.scanId, required this.acceptedItems, required this.issueCount}): super._();


@override final  String scanId;
 final  BigInt acceptedItems;
 final  BigInt issueCount;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanEvent_CancelledCopyWith<ScanEvent_Cancelled> get copyWith => _$ScanEvent_CancelledCopyWithImpl<ScanEvent_Cancelled>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanEvent_Cancelled&&(identical(other.scanId, scanId) || other.scanId == scanId)&&(identical(other.acceptedItems, acceptedItems) || other.acceptedItems == acceptedItems)&&(identical(other.issueCount, issueCount) || other.issueCount == issueCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,scanId,acceptedItems,issueCount);
}

@override
String toString() {
    return 'ScanEvent.cancelled(scanId: $scanId, acceptedItems: $acceptedItems, issueCount: $issueCount)';
}


}

/// @nodoc
abstract mixin class $ScanEvent_CancelledCopyWith<$Res> implements $ScanEventCopyWith<$Res> {
  factory $ScanEvent_CancelledCopyWith(ScanEvent_Cancelled value, $Res Function(ScanEvent_Cancelled) _then) = _$ScanEvent_CancelledCopyWithImpl;
@override @useResult
$Res call({
 String scanId, BigInt acceptedItems, BigInt issueCount
});




}
/// @nodoc
class _$ScanEvent_CancelledCopyWithImpl<$Res>
    implements $ScanEvent_CancelledCopyWith<$Res> {
  _$ScanEvent_CancelledCopyWithImpl(this._self, this._then);

  final ScanEvent_Cancelled _self;
  final $Res Function(ScanEvent_Cancelled) _then;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? scanId = null,Object? acceptedItems = null,Object? issueCount = null,}) {
  return _then(ScanEvent_Cancelled(
scanId: null == scanId ? _self.scanId : scanId // ignore: cast_nullable_to_non_nullable
as String,acceptedItems: null == acceptedItems ? _self.acceptedItems : acceptedItems // ignore: cast_nullable_to_non_nullable
as BigInt,issueCount: null == issueCount ? _self.issueCount : issueCount // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class ScanEvent_Paused extends ScanEvent {
  const ScanEvent_Paused({required this.scanId, required this.visitedEntries, required this.acceptedItems, required this.issueCount}): super._();


@override final  String scanId;
 final  BigInt visitedEntries;
 final  BigInt acceptedItems;
 final  BigInt issueCount;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanEvent_PausedCopyWith<ScanEvent_Paused> get copyWith => _$ScanEvent_PausedCopyWithImpl<ScanEvent_Paused>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanEvent_Paused&&(identical(other.scanId, scanId) || other.scanId == scanId)&&(identical(other.visitedEntries, visitedEntries) || other.visitedEntries == visitedEntries)&&(identical(other.acceptedItems, acceptedItems) || other.acceptedItems == acceptedItems)&&(identical(other.issueCount, issueCount) || other.issueCount == issueCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,scanId,visitedEntries,acceptedItems,issueCount);
}

@override
String toString() {
    return 'ScanEvent.paused(scanId: $scanId, visitedEntries: $visitedEntries, acceptedItems: $acceptedItems, issueCount: $issueCount)';
}


}

/// @nodoc
abstract mixin class $ScanEvent_PausedCopyWith<$Res> implements $ScanEventCopyWith<$Res> {
  factory $ScanEvent_PausedCopyWith(ScanEvent_Paused value, $Res Function(ScanEvent_Paused) _then) = _$ScanEvent_PausedCopyWithImpl;
@override @useResult
$Res call({
 String scanId, BigInt visitedEntries, BigInt acceptedItems, BigInt issueCount
});




}
/// @nodoc
class _$ScanEvent_PausedCopyWithImpl<$Res>
    implements $ScanEvent_PausedCopyWith<$Res> {
  _$ScanEvent_PausedCopyWithImpl(this._self, this._then);

  final ScanEvent_Paused _self;
  final $Res Function(ScanEvent_Paused) _then;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? scanId = null,Object? visitedEntries = null,Object? acceptedItems = null,Object? issueCount = null,}) {
  return _then(ScanEvent_Paused(
scanId: null == scanId ? _self.scanId : scanId // ignore: cast_nullable_to_non_nullable
as String,visitedEntries: null == visitedEntries ? _self.visitedEntries : visitedEntries // ignore: cast_nullable_to_non_nullable
as BigInt,acceptedItems: null == acceptedItems ? _self.acceptedItems : acceptedItems // ignore: cast_nullable_to_non_nullable
as BigInt,issueCount: null == issueCount ? _self.issueCount : issueCount // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class ScanEvent_Stale extends ScanEvent {
  const ScanEvent_Stale({required this.scanId, required this.acceptedItems, required this.issueCount}): super._();


@override final  String scanId;
 final  BigInt acceptedItems;
 final  BigInt issueCount;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanEvent_StaleCopyWith<ScanEvent_Stale> get copyWith => _$ScanEvent_StaleCopyWithImpl<ScanEvent_Stale>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanEvent_Stale&&(identical(other.scanId, scanId) || other.scanId == scanId)&&(identical(other.acceptedItems, acceptedItems) || other.acceptedItems == acceptedItems)&&(identical(other.issueCount, issueCount) || other.issueCount == issueCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,scanId,acceptedItems,issueCount);
}

@override
String toString() {
    return 'ScanEvent.stale(scanId: $scanId, acceptedItems: $acceptedItems, issueCount: $issueCount)';
}


}

/// @nodoc
abstract mixin class $ScanEvent_StaleCopyWith<$Res> implements $ScanEventCopyWith<$Res> {
  factory $ScanEvent_StaleCopyWith(ScanEvent_Stale value, $Res Function(ScanEvent_Stale) _then) = _$ScanEvent_StaleCopyWithImpl;
@override @useResult
$Res call({
 String scanId, BigInt acceptedItems, BigInt issueCount
});




}
/// @nodoc
class _$ScanEvent_StaleCopyWithImpl<$Res>
    implements $ScanEvent_StaleCopyWith<$Res> {
  _$ScanEvent_StaleCopyWithImpl(this._self, this._then);

  final ScanEvent_Stale _self;
  final $Res Function(ScanEvent_Stale) _then;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? scanId = null,Object? acceptedItems = null,Object? issueCount = null,}) {
  return _then(ScanEvent_Stale(
scanId: null == scanId ? _self.scanId : scanId // ignore: cast_nullable_to_non_nullable
as String,acceptedItems: null == acceptedItems ? _self.acceptedItems : acceptedItems // ignore: cast_nullable_to_non_nullable
as BigInt,issueCount: null == issueCount ? _self.issueCount : issueCount // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class ScanEvent_Failed extends ScanEvent {
  const ScanEvent_Failed({required this.scanId, required this.code, required this.message}): super._();


@override final  String scanId;
 final  String code;
 final  String message;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanEvent_FailedCopyWith<ScanEvent_Failed> get copyWith => _$ScanEvent_FailedCopyWithImpl<ScanEvent_Failed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanEvent_Failed&&(identical(other.scanId, scanId) || other.scanId == scanId)&&(identical(other.code, code) || other.code == code)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,scanId,code,message);
}

@override
String toString() {
    return 'ScanEvent.failed(scanId: $scanId, code: $code, message: $message)';
}


}

/// @nodoc
abstract mixin class $ScanEvent_FailedCopyWith<$Res> implements $ScanEventCopyWith<$Res> {
  factory $ScanEvent_FailedCopyWith(ScanEvent_Failed value, $Res Function(ScanEvent_Failed) _then) = _$ScanEvent_FailedCopyWithImpl;
@override @useResult
$Res call({
 String scanId, String code, String message
});




}
/// @nodoc
class _$ScanEvent_FailedCopyWithImpl<$Res>
    implements $ScanEvent_FailedCopyWith<$Res> {
  _$ScanEvent_FailedCopyWithImpl(this._self, this._then);

  final ScanEvent_Failed _self;
  final $Res Function(ScanEvent_Failed) _then;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? scanId = null,Object? code = null,Object? message = null,}) {
  return _then(ScanEvent_Failed(
scanId: null == scanId ? _self.scanId : scanId // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class ScanEvent_AlreadyCovered extends ScanEvent {
  const ScanEvent_AlreadyCovered({required this.scanId, required this.rootId, required this.relativePath}): super._();


@override final  String scanId;
 final  String rootId;
 final  String relativePath;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ScanEvent_AlreadyCoveredCopyWith<ScanEvent_AlreadyCovered> get copyWith => _$ScanEvent_AlreadyCoveredCopyWithImpl<ScanEvent_AlreadyCovered>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ScanEvent_AlreadyCovered&&(identical(other.scanId, scanId) || other.scanId == scanId)&&(identical(other.rootId, rootId) || other.rootId == rootId)&&(identical(other.relativePath, relativePath) || other.relativePath == relativePath));
}


@override
int get hashCode {
    return Object.hash(runtimeType,scanId,rootId,relativePath);
}

@override
String toString() {
    return 'ScanEvent.alreadyCovered(scanId: $scanId, rootId: $rootId, relativePath: $relativePath)';
}


}

/// @nodoc
abstract mixin class $ScanEvent_AlreadyCoveredCopyWith<$Res> implements $ScanEventCopyWith<$Res> {
  factory $ScanEvent_AlreadyCoveredCopyWith(ScanEvent_AlreadyCovered value, $Res Function(ScanEvent_AlreadyCovered) _then) = _$ScanEvent_AlreadyCoveredCopyWithImpl;
@override @useResult
$Res call({
 String scanId, String rootId, String relativePath
});




}
/// @nodoc
class _$ScanEvent_AlreadyCoveredCopyWithImpl<$Res>
    implements $ScanEvent_AlreadyCoveredCopyWith<$Res> {
  _$ScanEvent_AlreadyCoveredCopyWithImpl(this._self, this._then);

  final ScanEvent_AlreadyCovered _self;
  final $Res Function(ScanEvent_AlreadyCovered) _then;

/// Create a copy of ScanEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? scanId = null,Object? rootId = null,Object? relativePath = null,}) {
  return _then(ScanEvent_AlreadyCovered(
scanId: null == scanId ? _self.scanId : scanId // ignore: cast_nullable_to_non_nullable
as String,rootId: null == rootId ? _self.rootId : rootId // ignore: cast_nullable_to_non_nullable
as String,relativePath: null == relativePath ? _self.relativePath : relativePath // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
