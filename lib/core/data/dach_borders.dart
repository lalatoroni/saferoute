// GENERIERT aus OpenStreetMap (© OpenStreetMap-Mitwirkende, ODbL),
// Stand 05./06.12.2026. Nicht von Hand bearbeiten, sondern neu erzeugen.
//
// Jeder Punkt liegt ~150 m vor der Grenze auf der Straße, die über die
// Grenze führt, in Ausreise-Fahrtrichtung. Geprüft: 800 m hinter der Grenze
// liegt das Zielland (Nominatim). Ausnahmen sind mit „ungefähr" markiert.

/// Ein Grenzübergang aus Sicht des Landes [from].
class BorderPoint {
  final String from;
  final String to;
  final double lon;
  final double lat;
  final String name;

  const BorderPoint(this.from, this.to, this.lon, this.lat, this.name);
}

const borderPoints = <BorderPoint>[
  // ── Ausreise aus DE ──
  BorderPoint('DE', 'AT', 10.65667, 47.55928, 'Füssen – Pinswang (A7)'), // trunk B179
  BorderPoint('DE', 'AT', 12.19424, 47.60547, 'Kiefersfelden – Kufstein (A93/A12)'), // motorway A 93
  BorderPoint('DE', 'AT', 9.73582, 47.54727, 'Lindau – Hörbranz (A96/A14)'), // motorway A14
  BorderPoint('DE', 'AT', 11.26734, 47.39798, 'Mittenwald – Scharnitz'), // primary B 2
  BorderPoint('DE', 'AT', 13.43033, 48.46376, 'Passau – Suben (A3/A8)'), // primary B137
  BorderPoint('DE', 'AT', 12.94254, 47.76830, 'Piding – Salzburg-Walserberg (A8/A1)'), // motorway A 8
  BorderPoint('DE', 'AT', 13.00963, 48.24965, 'Simbach – Braunau'), // primary B148
  BorderPoint('DE', 'BE', 6.13000, 50.70800, 'Aachen-Lichtenbusch – Eynatten (A44/E40)'), // ungefähr (≤ 1,5 km)
  BorderPoint('DE', 'CH', 8.71913, 47.74051, 'Bietingen – Thayngen (A81)'), // primary 15
  BorderPoint('DE', 'CH', 9.16127, 47.66188, 'Konstanz – Kreuzlingen'), // motorway A7
  BorderPoint('DE', 'CH', 7.75800, 47.54933, 'Rheinfelden (A861)'), // motorway A 861
  BorderPoint('DE', 'CH', 8.23258, 47.60887, 'Waldshut – Koblenz'), // primary
  BorderPoint('DE', 'CH', 7.60207, 47.58612, 'Weil am Rhein – Basel (A5/A2)'), // motorway A2
  BorderPoint('DE', 'CZ', 13.89840, 50.78300, 'Breitenau – Krásný Les (A17/D8)'), // motorway D8
  BorderPoint('DE', 'CZ', 12.85013, 49.34080, 'Furth im Wald – Folmava'), // primary 26
  BorderPoint('DE', 'CZ', 13.70441, 48.88102, 'Philippsreut – Strážný'), // primary Strážný CZ / D
  BorderPoint('DE', 'CZ', 12.25429, 50.08659, 'Schirnding – Pomezí nad Ohří'), // trunk 6
  BorderPoint('DE', 'CZ', 12.52208, 49.64243, 'Waidhaus – Rozvadov (A6/D5)'), // motorway D5
  BorderPoint('DE', 'DK', 9.32853, 54.80556, 'Ellund – Frøslev (A7/E45)'), // motorway A 7
  BorderPoint('DE', 'DK', 9.36138, 54.81607, 'Harrislee – Padborg'), // tertiary Industrivej
  BorderPoint('DE', 'DK', 9.40450, 54.83960, 'Kupfermühle – Kruså'), // secondary 170
  BorderPoint('DE', 'FR', 7.80187, 48.57371, 'Kehl – Strasbourg (Europabrücke)'), // primary
  BorderPoint('DE', 'FR', 7.54636, 47.81441, 'Neuenburg am Rhein – Chalampé (A5/A36)'), // primary Pont du Rhin
  BorderPoint('DE', 'FR', 6.95820, 49.20385, 'Saarbrücken – Goldene Bremm (A6/A320)'), // motorway A 6
  BorderPoint('DE', 'FR', 8.15813, 48.97945, 'Scheibenhard – Lauterbourg (B9)'), // trunk B 9
  BorderPoint('DE', 'LU', 6.36749, 49.47925, 'Perl – Schengen (A8/A13)'), // motorway A 13
  BorderPoint('DE', 'LU', 6.50193, 49.73324, 'Wasserbillig (A64/A1)'), // motorway A 64
  BorderPoint('DE', 'NL', 6.01891, 50.84623, 'Aachen – Bocholtz (A4/A76)'), // secondary Locht
  BorderPoint('DE', 'NL', 7.04340, 52.31371, 'Bad Bentheim – Oldenzaal (A30/A1)'), // motorway A1
  BorderPoint('DE', 'NL', 7.20931, 53.17681, 'Bunde – Nieuweschans (A280/A7)'), // motorway A7
  BorderPoint('DE', 'NL', 6.15000, 51.88500, 'Elten – Zevenaar (A3/A12)'), // ungefähr (≤ 1,5 km)
  BorderPoint('DE', 'NL', 6.99700, 52.21400, 'Gronau – Enschede'), // ungefähr (≤ 1,5 km)
  BorderPoint('DE', 'NL', 6.18100, 51.33300, 'Kaldenkirchen – Venlo (A61/A74)'), // ungefähr (≤ 1,5 km)
  BorderPoint('DE', 'PL', 14.71410, 51.69520, 'Forst – Olszyna (A15/A18)'), // ungefähr (≤ 1,5 km)
  BorderPoint('DE', 'PL', 14.55517, 52.34787, 'Frankfurt (Oder) – Słubice (Stadtbrücke)'), // primary 29
  BorderPoint('DE', 'PL', 14.58100, 52.30620, 'Frankfurt (Oder) – Świecko (A12/A2)'), // ungefähr (≤ 1,5 km)
  BorderPoint('DE', 'PL', 15.00090, 51.17590, 'Görlitz-Ludwigsdorf – Jędrzychowice (A4)'), // ungefähr (≤ 1,5 km)
  BorderPoint('DE', 'PL', 14.40330, 53.33800, 'Pomellen – Kołbaskowo (A11/A6)'), // ungefähr (≤ 1,5 km)
  // ── Ausreise aus AT ──
  BorderPoint('AT', 'CH', 9.63930, 47.45622, 'Höchst – St. Margrethen'), // primary 7
  BorderPoint('AT', 'CH', 10.46519, 46.88466, 'Martina – Pfunds'), // primary B185
  BorderPoint('AT', 'CZ', 14.98082, 48.77528, 'Gmünd – České Velenice'), // secondary třída Čsl. legií
  BorderPoint('AT', 'CZ', 14.45419, 48.64449, 'Wullowitz – Dolní Dvořiště'), // primary B310
  BorderPoint('AT', 'DE', 13.03396, 48.26093, 'Braunau – Simbach'), // secondary Innstraße
  BorderPoint('AT', 'DE', 9.73618, 47.54712, 'Hörbranz – Lindau (A14/A96)'), // motorway A14
  BorderPoint('AT', 'DE', 12.19373, 47.60506, 'Kufstein – Kiefersfelden (A12/A93)'), // motorway A 93
  BorderPoint('AT', 'DE', 12.94324, 47.76845, 'Salzburg-Walserberg – Piding (A1/A8)'), // motorway A 8
  BorderPoint('AT', 'DE', 11.26738, 47.39784, 'Scharnitz – Mittenwald'), // primary B 2
  BorderPoint('AT', 'DE', 13.42735, 48.45589, 'Suben – Passau (A8/A3)'), // tertiary Alte Innbrücke
  BorderPoint('AT', 'HU', 16.54493, 47.74147, 'Klingenbach – Sopron'), // primary 84
  BorderPoint('AT', 'IT', 11.50808, 47.00490, 'Brenner (A13/A22)'), // motorway A22
  BorderPoint('AT', 'LI', 9.57040, 47.21827, 'Feldkirch-Tisis – Schaanwald'), // primary L191
  BorderPoint('AT', 'SI', 14.25452, 46.43720, 'Loibltunnel'), // primary 101
  BorderPoint('AT', 'SI', 15.64511, 46.69083, 'Spielfeld – Šentilj (A9/A1)'), // motorway A1
  BorderPoint('AT', 'SK', 17.07265, 48.07097, 'Kittsee – Jarovce (A6/D4)'), // motorway D4
  // ── Ausreise aus CH ──
  BorderPoint('CH', 'AT', 10.46482, 46.88479, 'Martina – Pfunds'), // primary B185
  BorderPoint('CH', 'AT', 9.63921, 47.45573, 'St. Margrethen – Höchst'), // primary 7
  BorderPoint('CH', 'DE', 7.60216, 47.58601, 'Basel – Weil am Rhein (A2/A5)'), // motorway A2
  BorderPoint('CH', 'DE', 8.23322, 47.60853, 'Koblenz – Waldshut'), // primary
  BorderPoint('CH', 'DE', 9.16951, 47.65615, 'Kreuzlingen – Konstanz'), // secondary Emmishofer Straße
  BorderPoint('CH', 'DE', 7.75840, 47.54840, 'Rheinfelden (A861)'), // motorway A 861
  BorderPoint('CH', 'FR', 7.56324, 47.57525, 'Basel – Saint-Louis (A35)'), // motorway A 35
  BorderPoint('CH', 'FR', 6.98610, 47.49338, 'Boncourt – Delle (A16)'), // trunk N 19
  BorderPoint('CH', 'FR', 6.20691, 46.19208, 'Genf-Moillesulaz – Gaillard'), // secondary D 1205
  BorderPoint('CH', 'IT', 9.51383, 46.33281, 'Castasegna – Chiavenna'), // primary SS37
  BorderPoint('CH', 'IT', 9.03524, 45.83917, 'Chiasso – Brogeda (A2/A9)'), // motorway A2
  BorderPoint('CH', 'IT', 8.15148, 46.19657, 'Gondo – Simplon'), // primary 9S
  BorderPoint('CH', 'IT', 8.91390, 45.84131, 'Stabio – Gaggiolo'), // primary SP3
  BorderPoint('CH', 'LI', 9.48927, 47.16910, 'Buchs – Schaan'), // primary 16
  BorderPoint('CH', 'LI', 9.51196, 47.05672, 'Trübbach – Balzers'), // secondary 414
];

/// Anzeigenamen der Länder.
const countryNames = {
  'DE': 'Deutschland',
  'CH': 'Schweiz',
  'AT': 'Österreich',
  'FR': 'Frankreich',
  'LU': 'Luxemburg',
  'BE': 'Belgien',
  'NL': 'Niederlande',
  'DK': 'Dänemark',
  'PL': 'Polen',
  'CZ': 'Tschechien',
  'IT': 'Italien',
  'SI': 'Slowenien',
  'HU': 'Ungarn',
  'SK': 'Slowakei',
  'LI': 'Liechtenstein',
};
