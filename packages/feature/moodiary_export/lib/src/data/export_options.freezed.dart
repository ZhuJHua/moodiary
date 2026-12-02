// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'export_options.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ExportCommon {

 bool get includeMeta; ExportMediaPolicy get media; bool get merge; String get nameTemplate; bool get includePosition;
/// Create a copy of ExportCommon
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ExportCommonCopyWith<ExportCommon> get copyWith => _$ExportCommonCopyWithImpl<ExportCommon>(this as ExportCommon, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ExportCommon;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ExportCommon&&(identical(other.includeMeta, _this.includeMeta) || other.includeMeta == _this.includeMeta)&&(identical(other.media, _this.media) || other.media == _this.media)&&(identical(other.merge, _this.merge) || other.merge == _this.merge)&&(identical(other.nameTemplate, _this.nameTemplate) || other.nameTemplate == _this.nameTemplate)&&(identical(other.includePosition, _this.includePosition) || other.includePosition == _this.includePosition));
}


@override
int get hashCode {
  final _this = this as ExportCommon;
  return Object.hash(runtimeType,_this.includeMeta,_this.media,_this.merge,_this.nameTemplate,_this.includePosition);
}

@override
String toString() {
  final _this = this as ExportCommon;
  return 'ExportCommon(includeMeta: ${_this.includeMeta}, media: ${_this.media}, merge: ${_this.merge}, nameTemplate: ${_this.nameTemplate}, includePosition: ${_this.includePosition})';
}


}

/// @nodoc
abstract mixin class $ExportCommonCopyWith<$Res>  {
  factory $ExportCommonCopyWith(ExportCommon value, $Res Function(ExportCommon) _then) = _$ExportCommonCopyWithImpl;
@useResult
$Res call({
 bool includeMeta, ExportMediaPolicy media, bool merge, String nameTemplate, bool includePosition
});




}
/// @nodoc
class _$ExportCommonCopyWithImpl<$Res>
    implements $ExportCommonCopyWith<$Res> {
  _$ExportCommonCopyWithImpl(this._self, this._then);

  final ExportCommon _self;
  final $Res Function(ExportCommon) _then;

/// Create a copy of ExportCommon
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? includeMeta = null,Object? media = null,Object? merge = null,Object? nameTemplate = null,Object? includePosition = null,}) {
  return _then(ExportCommon(
includeMeta: null == includeMeta ? _self.includeMeta : includeMeta // ignore: cast_nullable_to_non_nullable
as bool,media: null == media ? _self.media : media // ignore: cast_nullable_to_non_nullable
as ExportMediaPolicy,merge: null == merge ? _self.merge : merge // ignore: cast_nullable_to_non_nullable
as bool,nameTemplate: null == nameTemplate ? _self.nameTemplate : nameTemplate // ignore: cast_nullable_to_non_nullable
as String,includePosition: null == includePosition ? _self.includePosition : includePosition // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}



/// @nodoc


class _ExportCommon extends ExportCommon {
  const _ExportCommon({this.includeMeta = true, this.media = ExportMediaPolicy.embed, this.merge = true, this.nameTemplate = '{date}', this.includePosition = false}): super._();
  

@override@JsonKey() final  bool includeMeta;
@override@JsonKey() final  ExportMediaPolicy media;
@override@JsonKey() final  bool merge;
@override@JsonKey() final  String nameTemplate;
@override@JsonKey() final  bool includePosition;

/// Create a copy of ExportCommon
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ExportCommonCopyWith<_ExportCommon> get copyWith => __$ExportCommonCopyWithImpl<_ExportCommon>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ExportCommon&&(identical(other.includeMeta, includeMeta) || other.includeMeta == includeMeta)&&(identical(other.media, media) || other.media == media)&&(identical(other.merge, merge) || other.merge == merge)&&(identical(other.nameTemplate, nameTemplate) || other.nameTemplate == nameTemplate)&&(identical(other.includePosition, includePosition) || other.includePosition == includePosition));
}


@override
int get hashCode {
    return Object.hash(runtimeType,includeMeta,media,merge,nameTemplate,includePosition);
}

@override
String toString() {
    return 'ExportCommon(includeMeta: $includeMeta, media: $media, merge: $merge, nameTemplate: $nameTemplate, includePosition: $includePosition)';
}


}

/// @nodoc
abstract mixin class _$ExportCommonCopyWith<$Res> implements $ExportCommonCopyWith<$Res> {
  factory _$ExportCommonCopyWith(_ExportCommon value, $Res Function(_ExportCommon) _then) = __$ExportCommonCopyWithImpl;
@override @useResult
$Res call({
 bool includeMeta, ExportMediaPolicy media, bool merge, String nameTemplate, bool includePosition
});




}
/// @nodoc
class __$ExportCommonCopyWithImpl<$Res>
    implements _$ExportCommonCopyWith<$Res> {
  __$ExportCommonCopyWithImpl(this._self, this._then);

  final _ExportCommon _self;
  final $Res Function(_ExportCommon) _then;

/// Create a copy of ExportCommon
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? includeMeta = null,Object? media = null,Object? merge = null,Object? nameTemplate = null,Object? includePosition = null,}) {
  return _then(_ExportCommon(
includeMeta: null == includeMeta ? _self.includeMeta : includeMeta // ignore: cast_nullable_to_non_nullable
as bool,media: null == media ? _self.media : media // ignore: cast_nullable_to_non_nullable
as ExportMediaPolicy,merge: null == merge ? _self.merge : merge // ignore: cast_nullable_to_non_nullable
as bool,nameTemplate: null == nameTemplate ? _self.nameTemplate : nameTemplate // ignore: cast_nullable_to_non_nullable
as String,includePosition: null == includePosition ? _self.includePosition : includePosition // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$LayoutExportOptions {

 ExportPaper get paper; int get margin; double get fontSizePt; double get lineSpacing; bool get firstLineIndent; String get eastAsiaFont; String get asciiFont;
/// Create a copy of LayoutExportOptions
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LayoutExportOptionsCopyWith<LayoutExportOptions> get copyWith => _$LayoutExportOptionsCopyWithImpl<LayoutExportOptions>(this as LayoutExportOptions, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LayoutExportOptions;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LayoutExportOptions&&(identical(other.paper, _this.paper) || other.paper == _this.paper)&&(identical(other.margin, _this.margin) || other.margin == _this.margin)&&(identical(other.fontSizePt, _this.fontSizePt) || other.fontSizePt == _this.fontSizePt)&&(identical(other.lineSpacing, _this.lineSpacing) || other.lineSpacing == _this.lineSpacing)&&(identical(other.firstLineIndent, _this.firstLineIndent) || other.firstLineIndent == _this.firstLineIndent)&&(identical(other.eastAsiaFont, _this.eastAsiaFont) || other.eastAsiaFont == _this.eastAsiaFont)&&(identical(other.asciiFont, _this.asciiFont) || other.asciiFont == _this.asciiFont));
}


@override
int get hashCode {
  final _this = this as LayoutExportOptions;
  return Object.hash(runtimeType,_this.paper,_this.margin,_this.fontSizePt,_this.lineSpacing,_this.firstLineIndent,_this.eastAsiaFont,_this.asciiFont);
}

@override
String toString() {
  final _this = this as LayoutExportOptions;
  return 'LayoutExportOptions(paper: ${_this.paper}, margin: ${_this.margin}, fontSizePt: ${_this.fontSizePt}, lineSpacing: ${_this.lineSpacing}, firstLineIndent: ${_this.firstLineIndent}, eastAsiaFont: ${_this.eastAsiaFont}, asciiFont: ${_this.asciiFont})';
}


}

/// @nodoc
abstract mixin class $LayoutExportOptionsCopyWith<$Res>  {
  factory $LayoutExportOptionsCopyWith(LayoutExportOptions value, $Res Function(LayoutExportOptions) _then) = _$LayoutExportOptionsCopyWithImpl;
@useResult
$Res call({
 ExportPaper paper, int margin, double fontSizePt, double lineSpacing, bool firstLineIndent, String eastAsiaFont, String asciiFont
});




}
/// @nodoc
class _$LayoutExportOptionsCopyWithImpl<$Res>
    implements $LayoutExportOptionsCopyWith<$Res> {
  _$LayoutExportOptionsCopyWithImpl(this._self, this._then);

  final LayoutExportOptions _self;
  final $Res Function(LayoutExportOptions) _then;

/// Create a copy of LayoutExportOptions
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? paper = null,Object? margin = null,Object? fontSizePt = null,Object? lineSpacing = null,Object? firstLineIndent = null,Object? eastAsiaFont = null,Object? asciiFont = null,}) {
  return _then(LayoutExportOptions(
paper: null == paper ? _self.paper : paper // ignore: cast_nullable_to_non_nullable
as ExportPaper,margin: null == margin ? _self.margin : margin // ignore: cast_nullable_to_non_nullable
as int,fontSizePt: null == fontSizePt ? _self.fontSizePt : fontSizePt // ignore: cast_nullable_to_non_nullable
as double,lineSpacing: null == lineSpacing ? _self.lineSpacing : lineSpacing // ignore: cast_nullable_to_non_nullable
as double,firstLineIndent: null == firstLineIndent ? _self.firstLineIndent : firstLineIndent // ignore: cast_nullable_to_non_nullable
as bool,eastAsiaFont: null == eastAsiaFont ? _self.eastAsiaFont : eastAsiaFont // ignore: cast_nullable_to_non_nullable
as String,asciiFont: null == asciiFont ? _self.asciiFont : asciiFont // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}



/// @nodoc


class _LayoutExportOptions extends LayoutExportOptions {
  const _LayoutExportOptions({this.paper = ExportPaper.a4, this.margin = 1440, this.fontSizePt = 11, this.lineSpacing = 1.5, this.firstLineIndent = true, this.eastAsiaFont = '', this.asciiFont = 'Georgia'}): super._();
  

@override@JsonKey() final  ExportPaper paper;
@override@JsonKey() final  int margin;
@override@JsonKey() final  double fontSizePt;
@override@JsonKey() final  double lineSpacing;
@override@JsonKey() final  bool firstLineIndent;
@override@JsonKey() final  String eastAsiaFont;
@override@JsonKey() final  String asciiFont;

/// Create a copy of LayoutExportOptions
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LayoutExportOptionsCopyWith<_LayoutExportOptions> get copyWith => __$LayoutExportOptionsCopyWithImpl<_LayoutExportOptions>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LayoutExportOptions&&(identical(other.paper, paper) || other.paper == paper)&&(identical(other.margin, margin) || other.margin == margin)&&(identical(other.fontSizePt, fontSizePt) || other.fontSizePt == fontSizePt)&&(identical(other.lineSpacing, lineSpacing) || other.lineSpacing == lineSpacing)&&(identical(other.firstLineIndent, firstLineIndent) || other.firstLineIndent == firstLineIndent)&&(identical(other.eastAsiaFont, eastAsiaFont) || other.eastAsiaFont == eastAsiaFont)&&(identical(other.asciiFont, asciiFont) || other.asciiFont == asciiFont));
}


@override
int get hashCode {
    return Object.hash(runtimeType,paper,margin,fontSizePt,lineSpacing,firstLineIndent,eastAsiaFont,asciiFont);
}

@override
String toString() {
    return 'LayoutExportOptions(paper: $paper, margin: $margin, fontSizePt: $fontSizePt, lineSpacing: $lineSpacing, firstLineIndent: $firstLineIndent, eastAsiaFont: $eastAsiaFont, asciiFont: $asciiFont)';
}


}

/// @nodoc
abstract mixin class _$LayoutExportOptionsCopyWith<$Res> implements $LayoutExportOptionsCopyWith<$Res> {
  factory _$LayoutExportOptionsCopyWith(_LayoutExportOptions value, $Res Function(_LayoutExportOptions) _then) = __$LayoutExportOptionsCopyWithImpl;
@override @useResult
$Res call({
 ExportPaper paper, int margin, double fontSizePt, double lineSpacing, bool firstLineIndent, String eastAsiaFont, String asciiFont
});




}
/// @nodoc
class __$LayoutExportOptionsCopyWithImpl<$Res>
    implements _$LayoutExportOptionsCopyWith<$Res> {
  __$LayoutExportOptionsCopyWithImpl(this._self, this._then);

  final _LayoutExportOptions _self;
  final $Res Function(_LayoutExportOptions) _then;

/// Create a copy of LayoutExportOptions
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? paper = null,Object? margin = null,Object? fontSizePt = null,Object? lineSpacing = null,Object? firstLineIndent = null,Object? eastAsiaFont = null,Object? asciiFont = null,}) {
  return _then(_LayoutExportOptions(
paper: null == paper ? _self.paper : paper // ignore: cast_nullable_to_non_nullable
as ExportPaper,margin: null == margin ? _self.margin : margin // ignore: cast_nullable_to_non_nullable
as int,fontSizePt: null == fontSizePt ? _self.fontSizePt : fontSizePt // ignore: cast_nullable_to_non_nullable
as double,lineSpacing: null == lineSpacing ? _self.lineSpacing : lineSpacing // ignore: cast_nullable_to_non_nullable
as double,firstLineIndent: null == firstLineIndent ? _self.firstLineIndent : firstLineIndent // ignore: cast_nullable_to_non_nullable
as bool,eastAsiaFont: null == eastAsiaFont ? _self.eastAsiaFont : eastAsiaFont // ignore: cast_nullable_to_non_nullable
as String,asciiFont: null == asciiFont ? _self.asciiFont : asciiFont // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$ImageExportOptions {

 Brightness? get brightness; double get widthDp; int get scale; bool get watermark;
/// Create a copy of ImageExportOptions
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ImageExportOptionsCopyWith<ImageExportOptions> get copyWith => _$ImageExportOptionsCopyWithImpl<ImageExportOptions>(this as ImageExportOptions, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ImageExportOptions;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ImageExportOptions&&(identical(other.brightness, _this.brightness) || other.brightness == _this.brightness)&&(identical(other.widthDp, _this.widthDp) || other.widthDp == _this.widthDp)&&(identical(other.scale, _this.scale) || other.scale == _this.scale)&&(identical(other.watermark, _this.watermark) || other.watermark == _this.watermark));
}


@override
int get hashCode {
  final _this = this as ImageExportOptions;
  return Object.hash(runtimeType,_this.brightness,_this.widthDp,_this.scale,_this.watermark);
}

@override
String toString() {
  final _this = this as ImageExportOptions;
  return 'ImageExportOptions(brightness: ${_this.brightness}, widthDp: ${_this.widthDp}, scale: ${_this.scale}, watermark: ${_this.watermark})';
}


}

/// @nodoc
abstract mixin class $ImageExportOptionsCopyWith<$Res>  {
  factory $ImageExportOptionsCopyWith(ImageExportOptions value, $Res Function(ImageExportOptions) _then) = _$ImageExportOptionsCopyWithImpl;
@useResult
$Res call({
 Brightness? brightness, double widthDp, int scale, bool watermark
});




}
/// @nodoc
class _$ImageExportOptionsCopyWithImpl<$Res>
    implements $ImageExportOptionsCopyWith<$Res> {
  _$ImageExportOptionsCopyWithImpl(this._self, this._then);

  final ImageExportOptions _self;
  final $Res Function(ImageExportOptions) _then;

/// Create a copy of ImageExportOptions
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? brightness = freezed,Object? widthDp = null,Object? scale = null,Object? watermark = null,}) {
  return _then(ImageExportOptions(
brightness: freezed == brightness ? _self.brightness : brightness // ignore: cast_nullable_to_non_nullable
as Brightness?,widthDp: null == widthDp ? _self.widthDp : widthDp // ignore: cast_nullable_to_non_nullable
as double,scale: null == scale ? _self.scale : scale // ignore: cast_nullable_to_non_nullable
as int,watermark: null == watermark ? _self.watermark : watermark // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}



/// @nodoc


class _ImageExportOptions extends ImageExportOptions {
  const _ImageExportOptions({this.brightness, this.widthDp = 360, this.scale = 3, this.watermark = true}): super._();
  

@override final  Brightness? brightness;
@override@JsonKey() final  double widthDp;
@override@JsonKey() final  int scale;
@override@JsonKey() final  bool watermark;

/// Create a copy of ImageExportOptions
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ImageExportOptionsCopyWith<_ImageExportOptions> get copyWith => __$ImageExportOptionsCopyWithImpl<_ImageExportOptions>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ImageExportOptions&&(identical(other.brightness, brightness) || other.brightness == brightness)&&(identical(other.widthDp, widthDp) || other.widthDp == widthDp)&&(identical(other.scale, scale) || other.scale == scale)&&(identical(other.watermark, watermark) || other.watermark == watermark));
}


@override
int get hashCode {
    return Object.hash(runtimeType,brightness,widthDp,scale,watermark);
}

@override
String toString() {
    return 'ImageExportOptions(brightness: $brightness, widthDp: $widthDp, scale: $scale, watermark: $watermark)';
}


}

/// @nodoc
abstract mixin class _$ImageExportOptionsCopyWith<$Res> implements $ImageExportOptionsCopyWith<$Res> {
  factory _$ImageExportOptionsCopyWith(_ImageExportOptions value, $Res Function(_ImageExportOptions) _then) = __$ImageExportOptionsCopyWithImpl;
@override @useResult
$Res call({
 Brightness? brightness, double widthDp, int scale, bool watermark
});




}
/// @nodoc
class __$ImageExportOptionsCopyWithImpl<$Res>
    implements _$ImageExportOptionsCopyWith<$Res> {
  __$ImageExportOptionsCopyWithImpl(this._self, this._then);

  final _ImageExportOptions _self;
  final $Res Function(_ImageExportOptions) _then;

/// Create a copy of ImageExportOptions
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? brightness = freezed,Object? widthDp = null,Object? scale = null,Object? watermark = null,}) {
  return _then(_ImageExportOptions(
brightness: freezed == brightness ? _self.brightness : brightness // ignore: cast_nullable_to_non_nullable
as Brightness?,widthDp: null == widthDp ? _self.widthDp : widthDp // ignore: cast_nullable_to_non_nullable
as double,scale: null == scale ? _self.scale : scale // ignore: cast_nullable_to_non_nullable
as int,watermark: null == watermark ? _self.watermark : watermark // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$ExportSettings {

 ExportCommon get common; LayoutExportOptions get docx; LayoutExportOptions get pdf; ImageExportOptions get image;
/// Create a copy of ExportSettings
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ExportSettingsCopyWith<ExportSettings> get copyWith => _$ExportSettingsCopyWithImpl<ExportSettings>(this as ExportSettings, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ExportSettings;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ExportSettings&&(identical(other.common, _this.common) || other.common == _this.common)&&(identical(other.docx, _this.docx) || other.docx == _this.docx)&&(identical(other.pdf, _this.pdf) || other.pdf == _this.pdf)&&(identical(other.image, _this.image) || other.image == _this.image));
}


@override
int get hashCode {
  final _this = this as ExportSettings;
  return Object.hash(runtimeType,_this.common,_this.docx,_this.pdf,_this.image);
}

@override
String toString() {
  final _this = this as ExportSettings;
  return 'ExportSettings(common: ${_this.common}, docx: ${_this.docx}, pdf: ${_this.pdf}, image: ${_this.image})';
}


}

/// @nodoc
abstract mixin class $ExportSettingsCopyWith<$Res>  {
  factory $ExportSettingsCopyWith(ExportSettings value, $Res Function(ExportSettings) _then) = _$ExportSettingsCopyWithImpl;
@useResult
$Res call({
 ExportCommon common, LayoutExportOptions docx, LayoutExportOptions pdf, ImageExportOptions image
});


$ExportCommonCopyWith<$Res> get common;$LayoutExportOptionsCopyWith<$Res> get docx;$LayoutExportOptionsCopyWith<$Res> get pdf;$ImageExportOptionsCopyWith<$Res> get image;

}
/// @nodoc
class _$ExportSettingsCopyWithImpl<$Res>
    implements $ExportSettingsCopyWith<$Res> {
  _$ExportSettingsCopyWithImpl(this._self, this._then);

  final ExportSettings _self;
  final $Res Function(ExportSettings) _then;

/// Create a copy of ExportSettings
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? common = null,Object? docx = null,Object? pdf = null,Object? image = null,}) {
  return _then(ExportSettings(
common: null == common ? _self.common : common // ignore: cast_nullable_to_non_nullable
as ExportCommon,docx: null == docx ? _self.docx : docx // ignore: cast_nullable_to_non_nullable
as LayoutExportOptions,pdf: null == pdf ? _self.pdf : pdf // ignore: cast_nullable_to_non_nullable
as LayoutExportOptions,image: null == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as ImageExportOptions,
  ));
}
/// Create a copy of ExportSettings
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ExportCommonCopyWith<$Res> get common {
  
  return $ExportCommonCopyWith<$Res>(_self.common, (value) {
    return _then(_self.copyWith(common: value));
  });
}/// Create a copy of ExportSettings
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LayoutExportOptionsCopyWith<$Res> get docx {
  
  return $LayoutExportOptionsCopyWith<$Res>(_self.docx, (value) {
    return _then(_self.copyWith(docx: value));
  });
}/// Create a copy of ExportSettings
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LayoutExportOptionsCopyWith<$Res> get pdf {
  
  return $LayoutExportOptionsCopyWith<$Res>(_self.pdf, (value) {
    return _then(_self.copyWith(pdf: value));
  });
}/// Create a copy of ExportSettings
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ImageExportOptionsCopyWith<$Res> get image {
  
  return $ImageExportOptionsCopyWith<$Res>(_self.image, (value) {
    return _then(_self.copyWith(image: value));
  });
}
}



/// @nodoc


class _ExportSettings extends ExportSettings {
  const _ExportSettings({this.common = const ExportCommon(), this.docx = const LayoutExportOptions(eastAsiaFont: '宋体'), this.pdf = const LayoutExportOptions(), this.image = const ImageExportOptions()}): super._();
  

@override@JsonKey() final  ExportCommon common;
@override@JsonKey() final  LayoutExportOptions docx;
@override@JsonKey() final  LayoutExportOptions pdf;
@override@JsonKey() final  ImageExportOptions image;

/// Create a copy of ExportSettings
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ExportSettingsCopyWith<_ExportSettings> get copyWith => __$ExportSettingsCopyWithImpl<_ExportSettings>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ExportSettings&&(identical(other.common, common) || other.common == common)&&(identical(other.docx, docx) || other.docx == docx)&&(identical(other.pdf, pdf) || other.pdf == pdf)&&(identical(other.image, image) || other.image == image));
}


@override
int get hashCode {
    return Object.hash(runtimeType,common,docx,pdf,image);
}

@override
String toString() {
    return 'ExportSettings(common: $common, docx: $docx, pdf: $pdf, image: $image)';
}


}

/// @nodoc
abstract mixin class _$ExportSettingsCopyWith<$Res> implements $ExportSettingsCopyWith<$Res> {
  factory _$ExportSettingsCopyWith(_ExportSettings value, $Res Function(_ExportSettings) _then) = __$ExportSettingsCopyWithImpl;
@override @useResult
$Res call({
 ExportCommon common, LayoutExportOptions docx, LayoutExportOptions pdf, ImageExportOptions image
});


@override $ExportCommonCopyWith<$Res> get common;@override $LayoutExportOptionsCopyWith<$Res> get docx;@override $LayoutExportOptionsCopyWith<$Res> get pdf;@override $ImageExportOptionsCopyWith<$Res> get image;

}
/// @nodoc
class __$ExportSettingsCopyWithImpl<$Res>
    implements _$ExportSettingsCopyWith<$Res> {
  __$ExportSettingsCopyWithImpl(this._self, this._then);

  final _ExportSettings _self;
  final $Res Function(_ExportSettings) _then;

/// Create a copy of ExportSettings
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? common = null,Object? docx = null,Object? pdf = null,Object? image = null,}) {
  return _then(_ExportSettings(
common: null == common ? _self.common : common // ignore: cast_nullable_to_non_nullable
as ExportCommon,docx: null == docx ? _self.docx : docx // ignore: cast_nullable_to_non_nullable
as LayoutExportOptions,pdf: null == pdf ? _self.pdf : pdf // ignore: cast_nullable_to_non_nullable
as LayoutExportOptions,image: null == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as ImageExportOptions,
  ));
}

/// Create a copy of ExportSettings
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ExportCommonCopyWith<$Res> get common {
  
  return $ExportCommonCopyWith<$Res>(_self.common, (value) {
    return _then(_self.copyWith(common: value));
  });
}/// Create a copy of ExportSettings
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LayoutExportOptionsCopyWith<$Res> get docx {
  
  return $LayoutExportOptionsCopyWith<$Res>(_self.docx, (value) {
    return _then(_self.copyWith(docx: value));
  });
}/// Create a copy of ExportSettings
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LayoutExportOptionsCopyWith<$Res> get pdf {
  
  return $LayoutExportOptionsCopyWith<$Res>(_self.pdf, (value) {
    return _then(_self.copyWith(pdf: value));
  });
}/// Create a copy of ExportSettings
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ImageExportOptionsCopyWith<$Res> get image {
  
  return $ImageExportOptionsCopyWith<$Res>(_self.image, (value) {
    return _then(_self.copyWith(image: value));
  });
}
}

// dart format on
