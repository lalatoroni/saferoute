// Grenzübergänge von Deutschland in alle neun Nachbarländer:
// {Land: [[lon, lat, Name], ...]}
//
// Geprüft am 05.12.2026 mit OpenStreetMap/Nominatim: Jeder Punkt liegt
// höchstens ~1,5 km von der Grenze zum genannten Land entfernt, an der
// Straße des Übergangs. Valhalla rastet auf die nächste Straße ein — das
// kann im Einzelfall eine Nebenstraße direkt am Übergang sein.
//
// Die vorherige Liste (14 Punkte) lag größtenteils nicht an einer deutschen
// Grenze (z. B. „Oppeln – Kandrzin" mitten in Polen, „Strasbourg – Kehl"
// 30 km westlich von Straßburg).
const dachBorderCrossings = {
  'CH': [
    [7.5960, 47.5920, 'Weil am Rhein – Basel (A5/A2)'],
    [7.7870, 47.5560, 'Rheinfelden (A861)'],
    [8.7080, 47.7400, 'Bietingen – Thayngen (A81)'],
    [9.1700, 47.6520, 'Konstanz – Kreuzlingen'],
    [8.2280, 47.6110, 'Waldshut – Koblenz'],
  ],
  'AT': [
    [12.9351, 47.7697, 'Piding – Salzburg-Walserberg (A8/A1)'],
    [12.1830, 47.6030, 'Kiefersfelden – Kufstein (A93/A12)'],
    [9.7340, 47.5510, 'Lindau – Hörbranz (A96/A14)'],
    [13.4360, 48.4530, 'Passau – Suben (A3/A8)'],
    [13.0340, 48.2590, 'Simbach – Braunau'],
    [10.6830, 47.5660, 'Füssen – Pinswang (A7)'],
    [11.2650, 47.4030, 'Mittenwald – Scharnitz'],
  ],
  'FR': [
    [7.7970, 48.5730, 'Kehl – Strasbourg (Europabrücke)'],
    [7.5380, 47.8180, 'Neuenburg am Rhein – Chalampé (A5/A36)'],
    [6.9380, 49.2110, 'Saarbrücken – Goldene Bremm (A6/A320)'],
    [8.1830, 48.9670, 'Scheibenhard – Lauterbourg (B9)'],
  ],
  'LU': [
    [6.3710, 49.4730, 'Perl – Schengen (A8/A13)'],
    [6.5020, 49.7150, 'Wasserbillig (A64/A1)'],
  ],
  'BE': [
    [6.1300, 50.7080, 'Aachen-Lichtenbusch – Eynatten (A44/E40)'],
  ],
  'NL': [
    [6.0260, 50.8510, 'Aachen – Bocholtz (A4/A76)'],
    [6.1810, 51.3330, 'Kaldenkirchen – Venlo (A61/A74)'],
    [6.1500, 51.8850, 'Elten – Zevenaar (A3/A12)'],
    [7.0353, 52.2989, 'Bad Bentheim – Oldenzaal (A30/A1)'],
    [7.2090, 53.1840, 'Bunde – Nieuweschans (A280/A7)'],
    [6.9970, 52.2140, 'Gronau – Enschede'],
  ],
  'DK': [
    [9.3000, 54.8080, 'Ellund – Frøslev (A7/E45)'],
    [9.3700, 54.8170, 'Harrislee – Padborg'],
    [9.4110, 54.8250, 'Kupfermühle – Kruså'],
  ],
  'PL': [
    [14.5810, 52.3062, 'Frankfurt (Oder) – Świecko (A12/A2)'],
    [14.5560, 52.3440, 'Frankfurt (Oder) – Słubice (Stadtbrücke)'],
    [14.7141, 51.6952, 'Forst – Olszyna (A15/A18)'],
    [14.4033, 53.3380, 'Pomellen – Kołbaskowo (A11/A6)'],
    [15.0009, 51.1759, 'Görlitz-Ludwigsdorf – Jędrzychowice (A4)'],
  ],
  'CZ': [
    [12.5230, 49.6540, 'Waidhaus – Rozvadov (A6/D5)'],
    [13.9005, 50.7953, 'Breitenau – Krásný Les (A17/D8)'],
    [12.2555, 50.0836, 'Schirnding – Pomezí nad Ohří'],
    [12.8530, 49.3260, 'Furth im Wald – Folmava'],
    [13.7033, 48.8786, 'Philippsreut – Strážný'],
  ],
};

/// Anzeigenamen der Nachbarländer.
const countryNames = {
  'CH': 'Schweiz',
  'AT': 'Österreich',
  'FR': 'Frankreich',
  'LU': 'Luxemburg',
  'BE': 'Belgien',
  'NL': 'Niederlande',
  'DK': 'Dänemark',
  'PL': 'Polen',
  'CZ': 'Tschechien',
};
