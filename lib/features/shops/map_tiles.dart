import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

/// Free, key-less base map styles.
enum MapLayerStyle { googleLike, modern, standard, satellite, dark }

const _esri = 'https://server.arcgisonline.com/ArcGIS/rest/services';
const _ua = 'com.example.zewar_hisaab';

/// Attribution text for [style].
String mapAttribution(MapLayerStyle style) => switch (style) {
      MapLayerStyle.googleLike => '© CARTO · © OpenStreetMap contributors',
      MapLayerStyle.modern => '© Esri · © OpenStreetMap contributors',
      MapLayerStyle.standard => '© OpenStreetMap contributors',
      MapLayerStyle.satellite => '© Esri World Imagery · Labels © Esri',
      MapLayerStyle.dark => '© OpenStreetMap contributors',
    };

/// Default style for the current theme.
MapLayerStyle defaultMapStyle(Brightness brightness) =>
    brightness == Brightness.dark ? MapLayerStyle.dark : MapLayerStyle.googleLike;

/// Base tile layers for [style]. Satellite returns a Google-style "hybrid"
/// stack (imagery + road network + place labels) so streets stay readable.
List<Widget> buildBaseTileLayers(MapLayerStyle style) {
  TileLayer layer(String url, {int maxNative = 18, List<String> subdomains = const [], TileBuilder? builder}) =>
      TileLayer(
        key: ValueKey('$style|$url'),
        urlTemplate: url,
        subdomains: subdomains,
        userAgentPackageName: _ua,
        maxNativeZoom: maxNative,
        tileBuilder: builder,
        keepBuffer: 3,
        panBuffer: 1,
      );

  return switch (style) {
    // Cleaner Google-like map style: CartoDB Voyager soft pastel theme & clear street hierarchy
    MapLayerStyle.googleLike => [
        layer(
          'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
          subdomains: ['a', 'b', 'c', 'd'],
          maxNative: 20,
        ),
      ],
    // English labels, soft grey roads – Esri Topo.
    MapLayerStyle.modern => [
        layer('$_esri/World_Topo_Map/MapServer/tile/{z}/{y}/{x}'),
      ],
    MapLayerStyle.standard => [
        layer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', maxNative: 19),
      ],
    MapLayerStyle.satellite => [
        layer('$_esri/World_Imagery/MapServer/tile/{z}/{y}/{x}'),
        layer('$_esri/Reference/World_Transportation/MapServer/tile/{z}/{y}/{x}'),
        layer(
          '$_esri/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
        ),
      ],
    MapLayerStyle.dark => [
        layer(
          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          maxNative: 19,
          builder: darkModeTileBuilder,
        ),
      ],
  };
}
