import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum Fuel {
  natural95('Natural 95', 'Kč/л'),
  diesel('Diesel', 'Kč/л'),
  lpg('LPG', 'Kč/л'),
  cng('CNG', 'Kč/кг');

  const Fuel(this.label, this.unit);
  final String label;
  final String unit;
}

class Station {
  Station.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        title = (j['name'] ?? j['brand'] ?? 'АЗС') as String,
        point = LatLng(
            (j['lat'] as num).toDouble(), (j['lon'] as num).toDouble()),
        price = (j['price'] as num?)?.toDouble(),
        confirmedAt = j['confirmed_at'] == null
            ? null
            : DateTime.parse(j['confirmed_at'] as String);

  final int id;
  final String title;
  final LatLng point;
  final double? price;
  final DateTime? confirmedAt;

  Color get freshness {
    if (confirmedAt == null) return Colors.blueGrey.shade300;
    final age = DateTime.now().difference(confirmedAt!);
    if (age.inHours < 24) return Colors.green.shade700;
    if (age.inDays < 3) return Colors.amber.shade800;
    return Colors.grey.shade600;
  }

  String get ageText {
    if (confirmedAt == null) return 'ціни ще немає';
    final age = DateTime.now().difference(confirmedAt!);
    if (age.inHours < 1) return 'щойно';
    if (age.inHours < 24) return '${age.inHours} год тому';
    return '${age.inDays} дн. тому';
  }
}

Future<List<Station>> fetchStations(
    LatLng center, Fuel fuel, int radiusM) async {
  final rows = await Supabase.instance.client.rpc('stations_nearby', params: {
    'p_lat': center.latitude,
    'p_lon': center.longitude,
    'p_fuel': fuel.name,
    'p_radius_m': radiusM,
  }) as List<dynamic>;
  return rows
      .map((r) => Station.fromJson(r as Map<String, dynamic>))
      .toList();
}
