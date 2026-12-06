// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'app_settings_controller.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AppSettings {

 MuiThemeData get lightTheme; MuiThemeData get darkTheme; MuiThemeData get highContrastLightTheme; MuiThemeData get highContrastDarkTheme; MThemeMode get themeMode; Color? get systemAccentSeed; MuiFontConfig get fontConfig; ({String family, String path,})? get editorFont;
/// Create a copy of AppSettings
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppSettingsCopyWith<AppSettings> get copyWith => _$AppSettingsCopyWithImpl<AppSettings>(this as AppSettings, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AppSettings;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppSettings&&(identical(other.lightTheme, _this.lightTheme) || other.lightTheme == _this.lightTheme)&&(identical(other.darkTheme, _this.darkTheme) || other.darkTheme == _this.darkTheme)&&(identical(other.highContrastLightTheme, _this.highContrastLightTheme) || other.highContrastLightTheme == _this.highContrastLightTheme)&&(identical(other.highContrastDarkTheme, _this.highContrastDarkTheme) || other.highContrastDarkTheme == _this.highContrastDarkTheme)&&(identical(other.themeMode, _this.themeMode) || other.themeMode == _this.themeMode)&&(identical(other.systemAccentSeed, _this.systemAccentSeed) || other.systemAccentSeed == _this.systemAccentSeed)&&(identical(other.fontConfig, _this.fontConfig) || other.fontConfig == _this.fontConfig)&&(identical(other.editorFont, _this.editorFont) || other.editorFont == _this.editorFont));
}


@override
int get hashCode {
  final _this = this as AppSettings;
  return Object.hash(runtimeType,_this.lightTheme,_this.darkTheme,_this.highContrastLightTheme,_this.highContrastDarkTheme,_this.themeMode,_this.systemAccentSeed,_this.fontConfig,_this.editorFont);
}

@override
String toString() {
  final _this = this as AppSettings;
  return 'AppSettings(lightTheme: ${_this.lightTheme}, darkTheme: ${_this.darkTheme}, highContrastLightTheme: ${_this.highContrastLightTheme}, highContrastDarkTheme: ${_this.highContrastDarkTheme}, themeMode: ${_this.themeMode}, systemAccentSeed: ${_this.systemAccentSeed}, fontConfig: ${_this.fontConfig}, editorFont: ${_this.editorFont})';
}


}

/// @nodoc
abstract mixin class $AppSettingsCopyWith<$Res>  {
  factory $AppSettingsCopyWith(AppSettings value, $Res Function(AppSettings) _then) = _$AppSettingsCopyWithImpl;
@useResult
$Res call({
 MuiThemeData lightTheme, MuiThemeData darkTheme, MuiThemeData highContrastLightTheme, MuiThemeData highContrastDarkTheme, MThemeMode themeMode, Color? systemAccentSeed, MuiFontConfig fontConfig, ({String family, String path,})? editorFont
});




}
/// @nodoc
class _$AppSettingsCopyWithImpl<$Res>
    implements $AppSettingsCopyWith<$Res> {
  _$AppSettingsCopyWithImpl(this._self, this._then);

  final AppSettings _self;
  final $Res Function(AppSettings) _then;

/// Create a copy of AppSettings
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? lightTheme = null,Object? darkTheme = null,Object? highContrastLightTheme = null,Object? highContrastDarkTheme = null,Object? themeMode = null,Object? systemAccentSeed = freezed,Object? fontConfig = null,Object? editorFont = freezed,}) {
  return _then(AppSettings(
lightTheme: null == lightTheme ? _self.lightTheme : lightTheme // ignore: cast_nullable_to_non_nullable
as MuiThemeData,darkTheme: null == darkTheme ? _self.darkTheme : darkTheme // ignore: cast_nullable_to_non_nullable
as MuiThemeData,highContrastLightTheme: null == highContrastLightTheme ? _self.highContrastLightTheme : highContrastLightTheme // ignore: cast_nullable_to_non_nullable
as MuiThemeData,highContrastDarkTheme: null == highContrastDarkTheme ? _self.highContrastDarkTheme : highContrastDarkTheme // ignore: cast_nullable_to_non_nullable
as MuiThemeData,themeMode: null == themeMode ? _self.themeMode : themeMode // ignore: cast_nullable_to_non_nullable
as MThemeMode,systemAccentSeed: freezed == systemAccentSeed ? _self.systemAccentSeed : systemAccentSeed // ignore: cast_nullable_to_non_nullable
as Color?,fontConfig: null == fontConfig ? _self.fontConfig : fontConfig // ignore: cast_nullable_to_non_nullable
as MuiFontConfig,editorFont: freezed == editorFont ? _self.editorFont : editorFont // ignore: cast_nullable_to_non_nullable
as ({String family, String path,})?,
  ));
}

}



/// @nodoc


class _AppSettings extends AppSettings {
  const _AppSettings({required this.lightTheme, required this.darkTheme, required this.highContrastLightTheme, required this.highContrastDarkTheme, required this.themeMode, required this.systemAccentSeed, required this.fontConfig, required this.editorFont}): super._();
  

@override final  MuiThemeData lightTheme;
@override final  MuiThemeData darkTheme;
@override final  MuiThemeData highContrastLightTheme;
@override final  MuiThemeData highContrastDarkTheme;
@override final  MThemeMode themeMode;
@override final  Color? systemAccentSeed;
@override final  MuiFontConfig fontConfig;
@override final  ({String family, String path,})? editorFont;

/// Create a copy of AppSettings
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AppSettingsCopyWith<_AppSettings> get copyWith => __$AppSettingsCopyWithImpl<_AppSettings>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AppSettings&&(identical(other.lightTheme, lightTheme) || other.lightTheme == lightTheme)&&(identical(other.darkTheme, darkTheme) || other.darkTheme == darkTheme)&&(identical(other.highContrastLightTheme, highContrastLightTheme) || other.highContrastLightTheme == highContrastLightTheme)&&(identical(other.highContrastDarkTheme, highContrastDarkTheme) || other.highContrastDarkTheme == highContrastDarkTheme)&&(identical(other.themeMode, themeMode) || other.themeMode == themeMode)&&(identical(other.systemAccentSeed, systemAccentSeed) || other.systemAccentSeed == systemAccentSeed)&&(identical(other.fontConfig, fontConfig) || other.fontConfig == fontConfig)&&(identical(other.editorFont, editorFont) || other.editorFont == editorFont));
}


@override
int get hashCode {
    return Object.hash(runtimeType,lightTheme,darkTheme,highContrastLightTheme,highContrastDarkTheme,themeMode,systemAccentSeed,fontConfig,editorFont);
}

@override
String toString() {
    return 'AppSettings(lightTheme: $lightTheme, darkTheme: $darkTheme, highContrastLightTheme: $highContrastLightTheme, highContrastDarkTheme: $highContrastDarkTheme, themeMode: $themeMode, systemAccentSeed: $systemAccentSeed, fontConfig: $fontConfig, editorFont: $editorFont)';
}


}

/// @nodoc
abstract mixin class _$AppSettingsCopyWith<$Res> implements $AppSettingsCopyWith<$Res> {
  factory _$AppSettingsCopyWith(_AppSettings value, $Res Function(_AppSettings) _then) = __$AppSettingsCopyWithImpl;
@override @useResult
$Res call({
 MuiThemeData lightTheme, MuiThemeData darkTheme, MuiThemeData highContrastLightTheme, MuiThemeData highContrastDarkTheme, MThemeMode themeMode, Color? systemAccentSeed, MuiFontConfig fontConfig, ({String family, String path,})? editorFont
});




}
/// @nodoc
class __$AppSettingsCopyWithImpl<$Res>
    implements _$AppSettingsCopyWith<$Res> {
  __$AppSettingsCopyWithImpl(this._self, this._then);

  final _AppSettings _self;
  final $Res Function(_AppSettings) _then;

/// Create a copy of AppSettings
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? lightTheme = null,Object? darkTheme = null,Object? highContrastLightTheme = null,Object? highContrastDarkTheme = null,Object? themeMode = null,Object? systemAccentSeed = freezed,Object? fontConfig = null,Object? editorFont = freezed,}) {
  return _then(_AppSettings(
lightTheme: null == lightTheme ? _self.lightTheme : lightTheme // ignore: cast_nullable_to_non_nullable
as MuiThemeData,darkTheme: null == darkTheme ? _self.darkTheme : darkTheme // ignore: cast_nullable_to_non_nullable
as MuiThemeData,highContrastLightTheme: null == highContrastLightTheme ? _self.highContrastLightTheme : highContrastLightTheme // ignore: cast_nullable_to_non_nullable
as MuiThemeData,highContrastDarkTheme: null == highContrastDarkTheme ? _self.highContrastDarkTheme : highContrastDarkTheme // ignore: cast_nullable_to_non_nullable
as MuiThemeData,themeMode: null == themeMode ? _self.themeMode : themeMode // ignore: cast_nullable_to_non_nullable
as MThemeMode,systemAccentSeed: freezed == systemAccentSeed ? _self.systemAccentSeed : systemAccentSeed // ignore: cast_nullable_to_non_nullable
as Color?,fontConfig: null == fontConfig ? _self.fontConfig : fontConfig // ignore: cast_nullable_to_non_nullable
as MuiFontConfig,editorFont: freezed == editorFont ? _self.editorFont : editorFont // ignore: cast_nullable_to_non_nullable
as ({String family, String path,})?,
  ));
}


}

// dart format on
