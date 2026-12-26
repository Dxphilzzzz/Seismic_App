// Intensity: the same rules as the node's dashboard
// (SIM/web/ui/assets/js/utils/intensity.js) and the web app
// (Seismic-web/src/utils/intensity.ts). Keep the three in step.
//
// peis(): PHIVOLCS Earthquake Intensity Scale (I–X) estimated from the
// band-limited PGA (gravity removed, gal) that the node sends as `pga`:
// Worden et al. (2012) PGA -> MMI (USGS ShakeMap), then PEIS ≈ MMI
// (JICA–MMDA–PHIVOLCS 2004: PEIS VIII = MMI VIII–IX, IX = X–XI, X = XII).
// An estimate, ± ½ level. See SIM/workflow/MAGNITUDE_RRL.md.
//
// The WEAK / MODERATE / STRONG labels (total acceleration incl. gravity,
// 10.5 / 12 m/s²) stay in models/seismic_data.dart for the old app rule.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const peisNames = [
  'Scarcely Perceptible',
  'Slightly Felt',
  'Weak',
  'Moderately Strong',
  'Strong',
  'Very Strong',
  'Destructive',
  'Very Destructive',
  'Devastating',
  'Completely Devastating',
];
const romans = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X'];

/// Full-screen alarm + sound from this PEIS level up (user decision 2026-12-15).
const alertLevel = 4;

/// Silent "Shaking felt" notice from this level up.
const noticeLevel = 3;

/// The two newest readings at most this far apart = consecutive 2-s windows.
const consecutive = Duration(milliseconds: 4500);

enum PeisTone { weak, moderate, strong }

const toneColors = {
  PeisTone.weak: Color(0xFF22C55E),
  PeisTone.moderate: Color(0xFFF59E0B),
  PeisTone.strong: Color(0xFFEF4444),
};

class PeisInfo {
  final int level;
  final double? mmi;
  const PeisInfo(this.level, [this.mmi]);

  String get roman => romans[level - 1];
  String get name => peisNames[level - 1];
  PeisTone get tone => level <= 3
      ? PeisTone.weak
      : level <= 5
      ? PeisTone.moderate
      : PeisTone.strong;
  Color get color => toneColors[tone]!;
  String get label => 'PEIS $roman';
}

/// Worden et al. (2012), PGA in gal, three segments (USGS ShakeLib wgrw12).
double mmiFromPga(double pgaGal) {
  final l = math.log(math.max(pgaGal, 1e-3)) / math.ln10;
  final mmi = l < 0.14
      ? 1.71 + 2.08 * l
      : l < 1.57
      ? 1.78 + 1.55 * l
      : -1.6 + 3.7 * l;
  return mmi.clamp(1.0, 12.0);
}

int _peisFromMmi(double mmi) {
  final m = mmi.round();
  if (m <= 7) return math.max(1, m);
  if (m <= 9) return 8;
  if (m <= 11) return 9;
  return 10;
}

/// PEIS estimate from the band-limited PGA (gal); null without a PGA.
PeisInfo? peis(double? pgaGal) {
  if (pgaGal == null || !pgaGal.isFinite) return null;
  final mmi = mmiFromPga(pgaGal);
  return PeisInfo(_peisFromMmi(mmi), mmi);
}

class Sustained<T> {
  final int level;
  final T? peak;
  const Sustained(this.level, this.peak);
}

/// Sustained level (rejects knocks), shared by the alarm and the "Right now"
/// card: the highest PEIS level BOTH of the 2 newest readings reach, if they
/// come from consecutive 2-s windows. [newestFirst] is newest first.
Sustained<T> sustained<T>(
  List<T> newestFirst, {
  required DateTime Function(T) time,
  required double? Function(T) pga,
}) {
  if (newestFirst.length < 2) {
    return Sustained(0, newestFirst.isEmpty ? null : newestFirst.first);
  }
  final a = newestFirst[0], b = newestFirst[1];
  if (time(a).difference(time(b)) > consecutive) return Sustained(0, a);
  final level = math.min(peis(pga(a))?.level ?? 0, peis(pga(b))?.level ?? 0);
  return Sustained(level, (pga(a) ?? -1) >= (pga(b) ?? -1) ? a : b);
}
