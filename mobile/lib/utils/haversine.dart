import 'dart:math' as math;

double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const radians = math.pi / 180.0;
  final dLat = (lat2 - lat1) * radians / 2.0;
  final dLng = (lng2 - lng1) * radians / 2.0;
  final sinDLat = math.sin(dLat);
  final sinDLng = math.sin(dLng);
  final a = sinDLat * sinDLat +
      math.cos(lat1 * radians) *
          math.cos(lat2 * radians) *
          sinDLng *
          sinDLng;
  return 6371.0 * 2.0 * math.asin(math.sqrt(math.min(1.0, a)));
}
