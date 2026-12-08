export class GeoUtil {
  private static readonly EARTH_RADIUS_METERS: number = 6371000.0;
  private static readonly MILES_COUNTRIES: string[] = ['US', 'GB', 'LR', 'MM'];

  static distanceMeters(lat1: number, lon1: number, lat2: number, lon2: number): number {
    const rad = Math.PI / 180.0;
    const phi1 = lat1 * rad;
    const phi2 = lat2 * rad;
    const dPhi = (lat2 - lat1) * rad;
    const dLambda = (lon2 - lon1) * rad;
    const sinPhi = Math.sin(dPhi / 2.0);
    const sinLam = Math.sin(dLambda / 2.0);
    const a = sinPhi * sinPhi + Math.cos(phi1) * Math.cos(phi2) * sinLam * sinLam;
    return 2.0 * GeoUtil.EARTH_RADIUS_METERS * Math.atan2(Math.sqrt(a), Math.sqrt(1.0 - a));
  }

  static getDistanceWithUnit(
    startLat: number,
    startLon: number,
    endLat: number,
    endLon: number,
    countryCode: string
  ): string {
    const usingMiles = GeoUtil.MILES_COUNTRIES.indexOf(countryCode) >= 0;
    let distance = GeoUtil.distanceMeters(startLat, startLon, endLat, endLon) / 1000.0;
    if (usingMiles) {
      distance *= 0.62137119;
    }
    const rounded = Math.round(distance * 100.0) / 100.0;
    let formatted = rounded.toFixed(2);
    while (formatted.indexOf('.') >= 0 && (formatted.endsWith('0') || formatted.endsWith('.'))) {
      formatted = formatted.substring(0, formatted.length - 1);
    }
    return `${formatted} ${usingMiles ? 'mi' : 'km'}`;
  }
}
