enum UnitCategory {
  length,
  area,
  volume,
  mass,
  temperature,
  time,
  speed,
  fuel,
  pressure,
  work,
}

class CalcUnitDef {
  final String symbol;
  final String fnName;
  final String description;
  final UnitCategory category;
  final List<String> aliases;
  final double Function(double value) toBase;
  final double Function(double baseValue) fromBase;

  const CalcUnitDef({
    required this.symbol,
    required this.fnName,
    required this.description,
    required this.category,
    required this.toBase,
    required this.fromBase,
    this.aliases = const [],
  });

  factory CalcUnitDef.linear({
    required String symbol,
    required String fnName,
    required String description,
    required UnitCategory category,
    required double factorToBase,
    List<String> aliases = const [],
  }) {
    return CalcUnitDef(
      symbol: symbol,
      fnName: fnName,
      description: description,
      category: category,
      aliases: aliases,
      toBase: (v) => v * factorToBase,
      fromBase: (b) => b / factorToBase,
    );
  }
}

class UnitConverterEngine {
  static String categoryLabel(UnitCategory c) {
    switch (c) {
      case UnitCategory.length:
        return 'Length/Distance';
      case UnitCategory.area:
        return 'Area';
      case UnitCategory.volume:
        return 'Volume';
      case UnitCategory.mass:
        return 'Mass/Weight';
      case UnitCategory.temperature:
        return 'Temperature';
      case UnitCategory.time:
        return 'Time';
      case UnitCategory.speed:
        return 'Speed';
      case UnitCategory.fuel:
        return 'Fuel';
      case UnitCategory.pressure:
        return 'Pressure';
      case UnitCategory.work:
        return 'Work';
    }
  }

  static final List<CalcUnitDef> allUnits = [
    // Length (base: meter)
    CalcUnitDef.linear(symbol: 'nm', fnName: 'nm', description: 'Nanometre', category: UnitCategory.length, factorToBase: 1e-9, aliases: ['nanometer', 'nanometre', 'nanometers']),
    CalcUnitDef.linear(symbol: 'um', fnName: 'um', description: 'Micrometre', category: UnitCategory.length, factorToBase: 1e-6, aliases: ['µm', 'micrometer', 'micrometre']),
    CalcUnitDef.linear(symbol: 'mm', fnName: 'mm', description: 'Millimetre', category: UnitCategory.length, factorToBase: 0.001, aliases: ['millimeter', 'millimetre', 'millimeters']),
    CalcUnitDef.linear(symbol: 'cm', fnName: 'cm', description: 'Centimetre', category: UnitCategory.length, factorToBase: 0.01, aliases: ['centimeter', 'centimetre', 'centimeters']),
    CalcUnitDef.linear(symbol: 'm', fnName: 'm', description: 'Metre', category: UnitCategory.length, factorToBase: 1.0, aliases: ['meter', 'metre', 'meters', 'metres']),
    CalcUnitDef.linear(symbol: 'km', fnName: 'km', description: 'Kilometre', category: UnitCategory.length, factorToBase: 1000.0, aliases: ['kilometer', 'kilometre', 'kilometers']),
    CalcUnitDef.linear(symbol: 'in', fnName: 'in', description: 'Inch', category: UnitCategory.length, factorToBase: 0.0254, aliases: ['inch', 'inches']),
    CalcUnitDef.linear(symbol: 'ft', fnName: 'ft', description: 'Feet', category: UnitCategory.length, factorToBase: 0.3048, aliases: ['foot', 'feet']),
    CalcUnitDef.linear(symbol: 'yd', fnName: 'yd', description: 'Yard', category: UnitCategory.length, factorToBase: 0.9144, aliases: ['yard', 'yards']),
    CalcUnitDef.linear(symbol: 'mi', fnName: 'mi', description: 'Miles', category: UnitCategory.length, factorToBase: 1609.344, aliases: ['mile', 'miles']),
    CalcUnitDef.linear(symbol: 'nmi', fnName: 'nmi', description: 'Nautical Mile', category: UnitCategory.length, factorToBase: 1852.0, aliases: ['nauticalmile']),
    CalcUnitDef.linear(symbol: 'fur', fnName: 'fur', description: 'Furlong', category: UnitCategory.length, factorToBase: 201.168, aliases: ['furlong', 'furlongs']),
    CalcUnitDef.linear(symbol: 'ly', fnName: 'ly', description: 'Light Year', category: UnitCategory.length, factorToBase: 9.4607304725808e15, aliases: ['lightyear', 'lightyears']),

    // Area (base: square meter)
    CalcUnitDef.linear(symbol: 'cm²', fnName: 'cm2', description: 'Square Centimetre', category: UnitCategory.area, factorToBase: 1e-4, aliases: ['sqcm']),
    CalcUnitDef.linear(symbol: 'm²', fnName: 'm2', description: 'Square Metre', category: UnitCategory.area, factorToBase: 1.0, aliases: ['sqm']),
    CalcUnitDef.linear(symbol: 'km²', fnName: 'km2', description: 'Square Kilometre', category: UnitCategory.area, factorToBase: 1e6, aliases: ['sqkm']),
    CalcUnitDef.linear(symbol: 'are', fnName: 'are', description: 'Are', category: UnitCategory.area, factorToBase: 100.0, aliases: ['ares']),
    CalcUnitDef.linear(symbol: 'ha', fnName: 'ha', description: 'Hectare', category: UnitCategory.area, factorToBase: 10000.0, aliases: ['hectare', 'hectares']),
    CalcUnitDef.linear(symbol: 'in²', fnName: 'in2', description: 'Square Inch', category: UnitCategory.area, factorToBase: 0.00064516, aliases: ['sqin']),
    CalcUnitDef.linear(symbol: 'ft²', fnName: 'ft2', description: 'Square Foot', category: UnitCategory.area, factorToBase: 0.09290304, aliases: ['sqft']),
    CalcUnitDef.linear(symbol: 'yd²', fnName: 'yd2', description: 'Square Yard', category: UnitCategory.area, factorToBase: 0.83612736, aliases: ['sqyd']),
    CalcUnitDef.linear(symbol: 'mi²', fnName: 'mi2', description: 'Square Mile', category: UnitCategory.area, factorToBase: 2589988.110336, aliases: ['sqmi']),
    CalcUnitDef.linear(symbol: 'ac', fnName: 'ac', description: 'Acre', category: UnitCategory.area, factorToBase: 4046.8564224, aliases: ['acre', 'acres']),

    // Volume (base: liter)
    CalcUnitDef.linear(symbol: 'cm³', fnName: 'cm3', description: 'Cubic Centimetre', category: UnitCategory.volume, factorToBase: 0.001, aliases: ['cc']),
    CalcUnitDef.linear(symbol: 'm³', fnName: 'm3', description: 'Cubic Metre', category: UnitCategory.volume, factorToBase: 1000.0),
    CalcUnitDef.linear(symbol: 'ml', fnName: 'ml', description: 'Millilitre', category: UnitCategory.volume, factorToBase: 0.001, aliases: ['milliliter', 'millilitre']),
    CalcUnitDef.linear(symbol: 'L', fnName: 'l', description: 'Litre', category: UnitCategory.volume, factorToBase: 1.0, aliases: ['liter', 'litre', 'liters', 'litres']),
    CalcUnitDef.linear(symbol: 'tsp', fnName: 'tsp', description: 'Teaspoon (US)', category: UnitCategory.volume, factorToBase: 0.00492892159375, aliases: ['teaspoon', 'teaspoons']),
    CalcUnitDef.linear(symbol: 'tbs', fnName: 'tbs', description: 'Tablespoon (US)', category: UnitCategory.volume, factorToBase: 0.01478676478125, aliases: ['tbsp', 'tablespoon', 'tablespoons']),
    CalcUnitDef.linear(symbol: 'cup', fnName: 'cup', description: 'Cup (US)', category: UnitCategory.volume, factorToBase: 0.2365882365, aliases: ['cups']),
    CalcUnitDef.linear(symbol: 'in³', fnName: 'in3', description: 'Cubic Inch', category: UnitCategory.volume, factorToBase: 0.016387064),
    CalcUnitDef.linear(symbol: 'ft³', fnName: 'ft3', description: 'Cubic Foot', category: UnitCategory.volume, factorToBase: 28.316846592),
    CalcUnitDef.linear(symbol: 'yd³', fnName: 'yd3', description: 'Cubic Yard', category: UnitCategory.volume, factorToBase: 764.554857984),
    CalcUnitDef.linear(symbol: 'gal', fnName: 'gal', description: 'Gallon (US)', category: UnitCategory.volume, factorToBase: 3.785411784, aliases: ['gallon', 'gallons']),
    CalcUnitDef.linear(symbol: 'gal(UK)', fnName: 'ukgal', description: 'Gallon (UK)', category: UnitCategory.volume, factorToBase: 4.54609),
    CalcUnitDef.linear(symbol: 'fl oz', fnName: 'floz', description: 'Fluid Ounce (US)', category: UnitCategory.volume, factorToBase: 0.0295735295625),
    CalcUnitDef.linear(symbol: 'fl oz(UK)', fnName: 'ukfloz', description: 'Fluid Ounce (UK)', category: UnitCategory.volume, factorToBase: 0.0284130625),
    CalcUnitDef.linear(symbol: 'qt', fnName: 'qt', description: 'Quart (US)', category: UnitCategory.volume, factorToBase: 0.946352946, aliases: ['quart', 'quarts']),
    CalcUnitDef.linear(symbol: 'qt(UK)', fnName: 'ukqt', description: 'Quart (UK)', category: UnitCategory.volume, factorToBase: 1.1365225),
    CalcUnitDef.linear(symbol: 'pt', fnName: 'pt', description: 'Pint (US)', category: UnitCategory.volume, factorToBase: 0.473176473, aliases: ['pint', 'pints']),
    CalcUnitDef.linear(symbol: 'pt(UK)', fnName: 'ukpt', description: 'Pint (UK)', category: UnitCategory.volume, factorToBase: 0.56826125),
    CalcUnitDef.linear(symbol: 'bbl', fnName: 'bbl', description: 'Barrel (US)', category: UnitCategory.volume, factorToBase: 158.987294928),
    CalcUnitDef.linear(symbol: 'bbl(UK)', fnName: 'ukbbl', description: 'Barrel (UK)', category: UnitCategory.volume, factorToBase: 163.65924),

    // Mass/Weight (base: kg)
    CalcUnitDef.linear(symbol: 'mg', fnName: 'mg', description: 'Milligram', category: UnitCategory.mass, factorToBase: 1e-6, aliases: ['milligram', 'milligrams']),
    CalcUnitDef.linear(symbol: 'g', fnName: 'g', description: 'Gram', category: UnitCategory.mass, factorToBase: 0.001, aliases: ['gram', 'grams']),
    CalcUnitDef.linear(symbol: 'kg', fnName: 'kg', description: 'Kilogram', category: UnitCategory.mass, factorToBase: 1.0, aliases: ['kilogram', 'kilograms']),
    CalcUnitDef.linear(symbol: 'ton', fnName: 'ton', description: 'Ton (metric)', category: UnitCategory.mass, factorToBase: 1000.0, aliases: ['tonne', 'tonnes', 'tons']),
    CalcUnitDef.linear(symbol: 'gr', fnName: 'gr', description: 'Grain', category: UnitCategory.mass, factorToBase: 0.00006479891),
    CalcUnitDef.linear(symbol: 'oz', fnName: 'oz', description: 'Ounce', category: UnitCategory.mass, factorToBase: 0.028349523125, aliases: ['ounce', 'ounces']),
    CalcUnitDef.linear(symbol: 'lb', fnName: 'lb', description: 'Pound', category: UnitCategory.mass, factorToBase: 0.45359237, aliases: ['lg', 'lbs', 'pound', 'pounds']),
    CalcUnitDef.linear(symbol: 'st', fnName: 'st', description: 'Stone', category: UnitCategory.mass, factorToBase: 6.35029318, aliases: ['stone', 'stones']),
    CalcUnitDef.linear(symbol: 'ston', fnName: 'ston', description: 'Ton (US/short)', category: UnitCategory.mass, factorToBase: 907.18474),
    CalcUnitDef.linear(symbol: 'lton', fnName: 'lton', description: 'Ton (UK/long)', category: UnitCategory.mass, factorToBase: 1016.0469088),

    // Speed (base: m/s)
    CalcUnitDef.linear(symbol: 'm/s', fnName: 'mps', description: 'Metre/second', category: UnitCategory.speed, factorToBase: 1.0),
    CalcUnitDef.linear(symbol: 'm/min', fnName: 'mpm', description: 'Metre/minute', category: UnitCategory.speed, factorToBase: 1.0 / 60.0),
    CalcUnitDef.linear(symbol: 'km/min', fnName: 'kpm', description: 'Kilometre/minute', category: UnitCategory.speed, factorToBase: 1000.0 / 60.0),
    CalcUnitDef.linear(symbol: 'km/h', fnName: 'kph', description: 'Kilometre/hour', category: UnitCategory.speed, factorToBase: 1000.0 / 3600.0, aliases: ['kmh', 'km/hr']),
    CalcUnitDef.linear(symbol: 'mi/h', fnName: 'mph', description: 'Mile/hour', category: UnitCategory.speed, factorToBase: 1609.344 / 3600.0),
    CalcUnitDef.linear(symbol: 'ft/s', fnName: 'fps', description: 'Foot/second', category: UnitCategory.speed, factorToBase: 0.3048),
    CalcUnitDef.linear(symbol: 'kn', fnName: 'kn', description: 'Knot', category: UnitCategory.speed, factorToBase: 1852.0 / 3600.0, aliases: ['knot', 'knots']),

    // Temperature (base: Celsius)
    CalcUnitDef(symbol: '°C', fnName: 'degC', description: 'Celsius', category: UnitCategory.temperature, aliases: ['celsius', 'degc'], toBase: (v) => v, fromBase: (c) => c),
    CalcUnitDef(symbol: '°F', fnName: 'degF', description: 'Fahrenheit', category: UnitCategory.temperature, aliases: ['fahrenheit', 'degf'], toBase: (v) => (v - 32.0) * 5.0 / 9.0, fromBase: (c) => c * 9.0 / 5.0 + 32.0),
    CalcUnitDef(symbol: 'K', fnName: 'degK', description: 'Kelvin', category: UnitCategory.temperature, aliases: ['kelvin', 'degk'], toBase: (v) => v - 273.15, fromBase: (c) => c + 273.15),
    CalcUnitDef(symbol: '°R', fnName: 'degR', description: 'Rankine', category: UnitCategory.temperature, aliases: ['rankine', 'degr'], toBase: (v) => (v - 491.67) * 5.0 / 9.0, fromBase: (c) => (c + 273.15) * 9.0 / 5.0),
    CalcUnitDef(symbol: '°D', fnName: 'degD', description: 'Delisle', category: UnitCategory.temperature, aliases: ['delisle', 'degd'], toBase: (v) => 100.0 - v * 2.0 / 3.0, fromBase: (c) => (100.0 - c) * 1.5),
    CalcUnitDef(symbol: '°N', fnName: 'degN', description: 'Newton', category: UnitCategory.temperature, aliases: ['degn'], toBase: (v) => v * 100.0 / 33.0, fromBase: (c) => c * 33.0 / 100.0),
    CalcUnitDef(symbol: '°Ré', fnName: 'degRe', description: 'Réaumur', category: UnitCategory.temperature, aliases: ['reaumur', 'degre'], toBase: (v) => v * 1.25, fromBase: (c) => c * 0.8),
    CalcUnitDef(symbol: '°Rø', fnName: 'degRo', description: 'Rømer', category: UnitCategory.temperature, aliases: ['romer', 'degro'], toBase: (v) => (v - 7.5) * 40.0 / 21.0, fromBase: (c) => c * 21.0 / 40.0 + 7.5),
    CalcUnitDef(symbol: 'Gas Mark', fnName: 'gas', description: 'Gas Mark', category: UnitCategory.temperature, aliases: ['gasmark'], toBase: (v) => ((250.0 + 25.0 * v) - 32.0) * 5.0 / 9.0, fromBase: (c) => (((c * 9.0 / 5.0 + 32.0) - 250.0) / 25.0)),

    // Time (base: seconds)
    CalcUnitDef.linear(symbol: 'ns', fnName: 'nsec', description: 'Nanosecond', category: UnitCategory.time, factorToBase: 1e-9),
    CalcUnitDef.linear(symbol: 'ms', fnName: 'msec', description: 'Millisecond', category: UnitCategory.time, factorToBase: 0.001),
    CalcUnitDef.linear(symbol: 'sec', fnName: 'sec', description: 'Second', category: UnitCategory.time, factorToBase: 1.0, aliases: ['s', 'second', 'seconds']),
    CalcUnitDef.linear(symbol: 'min', fnName: 'min', description: 'Minute', category: UnitCategory.time, factorToBase: 60.0, aliases: ['minute', 'minutes']),
    CalcUnitDef.linear(symbol: 'hours', fnName: 'hr', description: 'Hour', category: UnitCategory.time, factorToBase: 3600.0, aliases: ['h', 'hour', 'hours', 'hrs']),
    CalcUnitDef.linear(symbol: 'days', fnName: 'day', description: 'Day', category: UnitCategory.time, factorToBase: 86400.0, aliases: ['d', 'day', 'days']),
    CalcUnitDef.linear(symbol: 'weeks', fnName: 'wk', description: 'Week', category: UnitCategory.time, factorToBase: 604800.0, aliases: ['week', 'weeks']),
    CalcUnitDef.linear(symbol: 'months', fnName: 'mo', description: 'Month', category: UnitCategory.time, factorToBase: 2629746.0, aliases: ['month', 'months']),
    CalcUnitDef.linear(symbol: 'years', fnName: 'yr', description: 'Year', category: UnitCategory.time, factorToBase: 31556952.0, aliases: ['year', 'years', 'yrs']),

    // Fuel (base: km/L)
    CalcUnitDef(symbol: 'km/L', fnName: 'kml', description: 'Kilometers per liter', category: UnitCategory.fuel, toBase: (v) => v, fromBase: (b) => b),
    CalcUnitDef(symbol: 'MPL', fnName: 'mpl', description: 'Miles per liter', category: UnitCategory.fuel, toBase: (v) => v * 1.609344, fromBase: (b) => b / 1.609344),
    CalcUnitDef(symbol: 'MPG', fnName: 'mpg', description: 'Miles per US gallon', category: UnitCategory.fuel, toBase: (v) => v * 1.609344 / 3.785411784, fromBase: (b) => b * 3.785411784 / 1.609344),
    CalcUnitDef(symbol: 'MPG(UK)', fnName: 'ukmpg', description: 'Miles per UK gallon', category: UnitCategory.fuel, toBase: (v) => v * 1.609344 / 4.54609, fromBase: (b) => b * 4.54609 / 1.609344),
    CalcUnitDef(symbol: 'L/100km', fnName: 'lkm', description: 'Liters per 100 kilometers', category: UnitCategory.fuel, toBase: (v) => v == 0 ? 0 : 100.0 / v, fromBase: (b) => b == 0 ? 0 : 100.0 / b),
    CalcUnitDef(symbol: 'gal/100mi', fnName: 'gpm', description: 'Gallons per 100 miles', category: UnitCategory.fuel, toBase: (v) => v == 0 ? 0 : (100.0 * 1.609344) / (v * 3.785411784), fromBase: (b) => b == 0 ? 0 : (100.0 * 1.609344) / (b * 3.785411784)),

    // Pressure (base: Pascal)
    CalcUnitDef.linear(symbol: 'Pa', fnName: 'pa', description: 'Pascal', category: UnitCategory.pressure, factorToBase: 1.0),
    CalcUnitDef.linear(symbol: 'hPa', fnName: 'hpa', description: 'Hectopascal', category: UnitCategory.pressure, factorToBase: 100.0),
    CalcUnitDef.linear(symbol: 'bar', fnName: 'bar', description: 'Bar', category: UnitCategory.pressure, factorToBase: 100000.0),
    CalcUnitDef.linear(symbol: 'cmHg', fnName: 'cmhg', description: 'Centimetre of mercury', category: UnitCategory.pressure, factorToBase: 1333.22387415),
    CalcUnitDef.linear(symbol: 'inHg', fnName: 'inhg', description: 'Inch of mercury', category: UnitCategory.pressure, factorToBase: 3386.389),
    CalcUnitDef.linear(symbol: 'cmH2O', fnName: 'cmh2o', description: 'Centimetre of water', category: UnitCategory.pressure, factorToBase: 98.0665),
    CalcUnitDef.linear(symbol: 'inH2O', fnName: 'inh2o', description: 'Inch of water', category: UnitCategory.pressure, factorToBase: 249.08891),
    CalcUnitDef.linear(symbol: 'psi', fnName: 'psi', description: 'Pound per square inch', category: UnitCategory.pressure, factorToBase: 6894.757293168),
    CalcUnitDef.linear(symbol: 'psf', fnName: 'psf', description: 'Pound per square foot', category: UnitCategory.pressure, factorToBase: 47.88025898),
    CalcUnitDef.linear(symbol: 'atm', fnName: 'atm', description: 'Standard atmosphere', category: UnitCategory.pressure, factorToBase: 101325.0),
    CalcUnitDef.linear(symbol: 'kgf/cm2', fnName: 'kgfpcm2', description: 'Kilogram-force per square centimetre', category: UnitCategory.pressure, factorToBase: 98066.5),
    CalcUnitDef.linear(symbol: 'Torr', fnName: 'torr', description: 'Torr', category: UnitCategory.pressure, factorToBase: 133.322368421),

    // Work / Energy (base: Joule)
    CalcUnitDef.linear(symbol: 'J', fnName: 'j', description: 'Joule', category: UnitCategory.work, factorToBase: 1.0, aliases: ['joule', 'joules']),
    CalcUnitDef.linear(symbol: 'kJ', fnName: 'kj', description: 'Kilojoule', category: UnitCategory.work, factorToBase: 1000.0),
    CalcUnitDef.linear(symbol: 'cal', fnName: 'cal', description: 'Calorie', category: UnitCategory.work, factorToBase: 4.184),
    CalcUnitDef.linear(symbol: 'kcal', fnName: 'kcal', description: 'Kilocalorie', category: UnitCategory.work, factorToBase: 4184.0),
    CalcUnitDef.linear(symbol: 'Wh', fnName: 'wh', description: 'Watt-hour', category: UnitCategory.work, factorToBase: 3600.0),
    CalcUnitDef.linear(symbol: 'kWh', fnName: 'kwh', description: 'Kilowatt-hour', category: UnitCategory.work, factorToBase: 3600000.0),
    CalcUnitDef.linear(symbol: 'kgf-m', fnName: 'kgfm', description: 'Kilogram-force meter', category: UnitCategory.work, factorToBase: 9.80665),
    CalcUnitDef.linear(symbol: 'Nm', fnName: 'Nm', description: 'Newton metre', category: UnitCategory.work, factorToBase: 1.0),
    CalcUnitDef.linear(symbol: 'lbf-in', fnName: 'lbfin', description: 'Pound-inch', category: UnitCategory.work, factorToBase: 0.112984829),
    CalcUnitDef.linear(symbol: 'lbf-ft', fnName: 'lbfft', description: 'Pound-foot', category: UnitCategory.work, factorToBase: 1.355817948),
    CalcUnitDef.linear(symbol: 'BTU', fnName: 'btu', description: 'British thermal unit', category: UnitCategory.work, factorToBase: 1055.05585262),
    CalcUnitDef.linear(symbol: 'toe', fnName: 'to', description: 'Tonne of oil equivalent', category: UnitCategory.work, factorToBase: 4.1868e10),
  ];

  static List<CalcUnitDef> unitsForCategory(UnitCategory c) =>
      allUnits.where((u) => u.category == c).toList();

  static CalcUnitDef? findUnit(String token, {UnitCategory? preferredCategory}) {
    final lower = token.trim().toLowerCase();
    if (lower.isEmpty) return null;
    bool matches(CalcUnitDef u) =>
        u.fnName.toLowerCase() == lower ||
        u.symbol.toLowerCase() == lower ||
        u.aliases.any((a) => a.toLowerCase() == lower);

    if (preferredCategory != null) {
      for (final u in allUnits) {
        if (u.category == preferredCategory && matches(u)) return u;
      }
    }
    for (final u in allUnits) {
      if (matches(u)) return u;
    }
    return null;
  }

  static double? convert(double value, String fromToken, String toToken) {
    final from = findUnit(fromToken);
    if (from == null) return null;
    final to = findUnit(toToken, preferredCategory: from.category);
    if (to == null || from.category != to.category) return null;
    final base = from.toBase(value);
    return to.fromBase(base);
  }

  static double? convertDef(double value, CalcUnitDef from, CalcUnitDef to) {
    if (from.category != to.category) return null;
    return to.fromBase(from.toBase(value));
  }
}
