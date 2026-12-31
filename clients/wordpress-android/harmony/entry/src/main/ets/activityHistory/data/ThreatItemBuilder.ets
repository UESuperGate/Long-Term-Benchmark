import { ThreatRecord } from '../../persistence/model/ThreatRecord';

export interface BuiltThreatRow {
  id: number;
  header: string;
  subHeader: string;
  status: string;
  firstDetectedDate: string;
  firstDetectedMs: number;
}

function formatLongDate(ms: number): string {
  if (ms <= 0) {
    return '';
  }
  const d = new Date(ms);
  return d.toLocaleDateString();
}

export class ThreatItemBuilder {
  static buildHistoryRow(threat: ThreatRecord): BuiltThreatRow {
    const header = ThreatItemBuilder.titleForThreat(threat);
    const subHeader = ThreatItemBuilder.subtitleForHistory(threat);
    const detectedMs = threat.firstDetected > 0 ? threat.firstDetected : threat.fixedOn;
    return {
      id: threat.threatId,
      header,
      subHeader,
      status: threat.status.toLowerCase(),
      firstDetectedDate: formatLongDate(detectedMs),
      firstDetectedMs: detectedMs
    };
  }

  private static titleForThreat(threat: ThreatRecord): string {
    if (threat.fileName.length > 0) {
      return threat.fileName;
    }
    if (threat.signature.length > 0) {
      return threat.signature;
    }
    return threat.description;
  }

  private static subtitleForHistory(threat: ThreatRecord): string {
    const status = threat.status.toLowerCase();
    if (status === 'fixed' && threat.fixedOn > 0) {
      return formatLongDate(threat.fixedOn);
    }
    if (status === 'ignored') {
      return 'Ignored';
    }
    return threat.description;
  }
}