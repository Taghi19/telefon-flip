/// Elanın yerini göstərən kart: kiçik xəritə + ünvan + "Google Maps-də aç".
/// Koordinat yoxdursa xəritəsiz, ünvanla axtarış linki ilə göstərilir.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'ui.dart';

class LocationCard extends StatelessWidget {
  const LocationCard({
    super.key,
    required this.mapsUrl,
    this.lat,
    this.lng,
    this.title,
    this.subtitle,
    this.loading = false,
    this.extra,
  });

  final String mapsUrl;
  final double? lat, lng;
  final String? title; // məs. küçə ünvanı
  final String? subtitle; // məs. "Nəsimi r., Bakı"
  final bool loading;

  /// Ünvanın altında əlavə sətirlər (məs. ən yaxın metro)
  final Widget? extra;

  void _open() {
    HapticFeedback.selectionClick();
    launchUrl(Uri.parse(mapsUrl), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final hasMap = lat != null && lng != null;
    return Glass(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (hasMap)
          GestureDetector(
            onTap: _open,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
              child: SizedBox(
                height: AppSize.map,
                child: Stack(children: [
                  // Xəritə yalnız göstərmək üçündür — toxunanda Google Maps açılır
                  IgnorePointer(
                    child: FlutterMap(
                      options: MapOptions(
                        initialCenter: LatLng(lat!, lng!),
                        initialZoom: 15.5,
                        interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                        backgroundColor: context.palette.bg2,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}@2x.png',
                          subdomains: const ['a', 'b', 'c', 'd'],
                          userAgentPackageName: 'az.taghi.telefon_flip',
                        ),
                        MarkerLayer(markers: [
                          Marker(
                            point: LatLng(lat!, lng!),
                            width: AppSize.marker,
                            height: AppSize.marker,
                            alignment: Alignment.topCenter,
                            child: Icon(Icons.location_on_rounded, size: AppSize.marker, color: context.palette.green),
                          ),
                        ]),
                      ],
                    ),
                  ),
                  Positioned(
                    right: 6,
                    bottom: 4,
                    child: Text('© OpenStreetMap © CARTO',
                        style: TextStyle(fontSize: AppFont.caption, color: fade(context.palette.text, .55))),
                  ),
                ]),
              ),
            ),
          ),
        InkWell(
          onTap: _open,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
              Icon(Icons.place_outlined, size: AppSize.icon, color: context.palette.muted),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    (title ?? '').trim().isNotEmpty ? title!.trim() : (subtitle ?? 'Ünvan'),
                    style: context.type.callout.copyWith(fontWeight: FontWeight.w600),
                  ),
                  if ((title ?? '').trim().isNotEmpty && (subtitle ?? '').isNotEmpty)
                    Text(subtitle!, style: context.type.caption),
                  if (!hasMap)
                    Text(loading ? 'Xəritə yüklənir...' : 'Dəqiq nöqtə yoxdur — ünvanla axtarılacaq',
                        style: context.type.caption),
                ]),
              ),
              ]),
              const SizedBox(height: AppSpace.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.control, vertical: AppSpace.sm),
                decoration: BoxDecoration(
                  color: fade(context.palette.green, .14),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.map_outlined, size: AppSize.inlineIcon, color: context.palette.green),
                  SizedBox(width: AppSpace.compact),
                  Flexible(child: Text('Xəritədə aç',
                      style: TextStyle(color: context.palette.green, fontWeight: FontWeight.w600, fontSize: AppFont.footnote))),
                ]),
              ),
            ]),
          ),
        ),
        if (extra != null) ...[
          const Divider(indent: AppSpace.lg),
          extra!,
        ],
      ]),
    );
  }
}
