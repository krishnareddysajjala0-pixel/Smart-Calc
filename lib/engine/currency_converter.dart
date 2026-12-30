import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import '../models/app_settings.dart';

class CurrencyInfo {
  final String code;
  final String description;
  final String flag;
  final double usdRate; // how many units of this currency equal 1 USD
  final bool isCrypto;

  const CurrencyInfo({
    required this.code,
    required this.description,
    required this.flag,
    required this.usdRate,
    this.isCrypto = false,
  });

  String get fnName => code.toLowerCase();
  String get symbol => CurrencyConverterEngine.symbolForCode(code);
}

/// Supports all 156 fiat currencies and 5 cryptocurrencies from CalcNoteHelp/currency_converter.md.
class CurrencyConverterEngine {
  static const List<CurrencyInfo> defaultCurrencies = [
    CurrencyInfo(code: 'USD', description: 'United States Dollar', flag: '🇺🇸', usdRate: 1.0),
    CurrencyInfo(code: 'EUR', description: 'Euro Member Countries', flag: '🇪🇺', usdRate: 0.92),
    CurrencyInfo(code: 'JPY', description: 'Japan Yen', flag: '🇯🇵', usdRate: 151.0),
    CurrencyInfo(code: 'GBP', description: 'United Kingdom Pound', flag: '🇬🇧', usdRate: 0.79),
    CurrencyInfo(code: 'CHF', description: 'Switzerland Franc', flag: '🇨🇭', usdRate: 0.88),
    CurrencyInfo(code: 'AUD', description: 'Australia Dollar', flag: '🇦🇺', usdRate: 1.53),
    CurrencyInfo(code: 'CAD', description: 'Canada Dollar', flag: '🇨🇦', usdRate: 1.39),
    CurrencyInfo(code: 'INR', description: 'India Rupee', flag: '🇮🇳', usdRate: 84.5),
    CurrencyInfo(code: 'CNY', description: 'China Yuan Renminbi', flag: '🇨🇳', usdRate: 7.24),
    CurrencyInfo(code: 'KRW', description: 'Korea (South) Won', flag: '🇰🇷', usdRate: 1395.0),
    CurrencyInfo(code: 'SGD', description: 'Singapore Dollar', flag: '🇸🇬', usdRate: 1.34),
    CurrencyInfo(code: 'HKD', description: 'Hong Kong Dollar', flag: '🇭🇰', usdRate: 7.78),
    CurrencyInfo(code: 'NZD', description: 'New Zealand Dollar', flag: '🇳🇿', usdRate: 1.69),
    CurrencyInfo(code: 'RUB', description: 'Russia Ruble', flag: '🇷🇺', usdRate: 97.0),
    CurrencyInfo(code: 'BRL', description: 'Brazil Real', flag: '🇧🇷', usdRate: 5.8),
    CurrencyInfo(code: 'MXN', description: 'Mexico Peso', flag: '🇲🇽', usdRate: 20.3),
    CurrencyInfo(code: 'ARS', description: 'Argentina Peso', flag: '🇦🇷', usdRate: 1005.0),
    CurrencyInfo(code: 'BGN', description: 'Bulgaria Lev', flag: '🇧🇬', usdRate: 1.80),
    CurrencyInfo(code: 'BHD', description: 'Bahrain Dinar', flag: '🇧🇭', usdRate: 0.376),
    CurrencyInfo(code: 'CLP', description: 'Chile Peso', flag: '🇨🇱', usdRate: 975.0),
    CurrencyInfo(code: 'COP', description: 'Colombia Peso', flag: '🇨🇴', usdRate: 4380.0),
    CurrencyInfo(code: 'CZK', description: 'Czech Republic Koruna', flag: '🇨🇿', usdRate: 23.8),
    CurrencyInfo(code: 'DKK', description: 'Denmark Krone', flag: '🇩🇰', usdRate: 6.87),
    CurrencyInfo(code: 'HNL', description: 'Honduras Lempira', flag: '🇭🇳', usdRate: 25.2),
    CurrencyInfo(code: 'HRK', description: 'Croatia Kuna', flag: '🇭🇷', usdRate: 6.93),
    CurrencyInfo(code: 'HUF', description: 'Hungary Forint', flag: '🇭🇺', usdRate: 385.0),
    CurrencyInfo(code: 'IDR', description: 'Indonesia Rupiah', flag: '🇮🇩', usdRate: 15850.0),
    CurrencyInfo(code: 'ILS', description: 'Israel Shekel', flag: '🇮🇱', usdRate: 3.72),
    CurrencyInfo(code: 'JMD', description: 'Jamaica Dollar', flag: '🇯🇲', usdRate: 158.0),
    CurrencyInfo(code: 'KWD', description: 'Kuwait Dinar', flag: '🇰🇼', usdRate: 0.307),
    CurrencyInfo(code: 'LKR', description: 'Sri Lanka Rupee', flag: '🇱🇰', usdRate: 292.0),
    CurrencyInfo(code: 'MOP', description: 'Macau Pataca', flag: '🇲🇴', usdRate: 8.01),
    CurrencyInfo(code: 'MYR', description: 'Malaysia Ringgit', flag: '🇲🇾', usdRate: 4.46),
    CurrencyInfo(code: 'NIO', description: 'Nicaragua Cordoba', flag: '🇳🇮', usdRate: 36.8),
    CurrencyInfo(code: 'NOK', description: 'Norway Krone', flag: '🇳🇴', usdRate: 11.0),
    CurrencyInfo(code: 'OMR', description: 'Oman Rial', flag: '🇴🇲', usdRate: 0.385),
    CurrencyInfo(code: 'PAB', description: 'Panama Balboa', flag: '🇵🇦', usdRate: 1.0),
    CurrencyInfo(code: 'PHP', description: 'Philippines Peso', flag: '🇵🇭', usdRate: 58.6),
    CurrencyInfo(code: 'PLN', description: 'Poland Zloty', flag: '🇵🇱', usdRate: 4.05),
    CurrencyInfo(code: 'PYG', description: 'Paraguay Guarani', flag: '🇵🇾', usdRate: 7800.0),
    CurrencyInfo(code: 'QAR', description: 'Qatar Riyal', flag: '🇶🇦', usdRate: 3.64),
    CurrencyInfo(code: 'RON', description: 'Romania New Leu', flag: '🇷🇴', usdRate: 4.58),
    CurrencyInfo(code: 'SAR', description: 'Saudi Arabia Riyal', flag: '🇸🇦', usdRate: 3.75),
    CurrencyInfo(code: 'SEK', description: 'Sweden Krona', flag: '🇸🇪', usdRate: 10.9),
    CurrencyInfo(code: 'THB', description: 'Thailand Baht', flag: '🇹🇭', usdRate: 34.4),
    CurrencyInfo(code: 'TRY', description: 'Turkey Lira', flag: '🇹🇷', usdRate: 34.5),
    CurrencyInfo(code: 'TWD', description: 'New Taiwan Dollar', flag: '🇹🇼', usdRate: 32.4),
    CurrencyInfo(code: 'UYU', description: 'Peso Uruguayo', flag: '🇺🇾', usdRate: 42.5),
    CurrencyInfo(code: 'VND', description: 'Dong', flag: '🇻🇳', usdRate: 25400.0),
    CurrencyInfo(code: 'AED', description: 'UAE Dirham', flag: '🇦🇪', usdRate: 3.6725),
    CurrencyInfo(code: 'AFN', description: 'Afghani', flag: '🇦🇫', usdRate: 68.5),
    CurrencyInfo(code: 'ALL', description: 'Lek', flag: '🇦🇱', usdRate: 92.5),
    CurrencyInfo(code: 'AMD', description: 'Armenian Dram', flag: '🇦🇲', usdRate: 387.0),
    CurrencyInfo(code: 'AOA', description: 'Kwanza', flag: '🇦🇴', usdRate: 912.0),
    CurrencyInfo(code: 'AWG', description: 'Aruban Florin', flag: '🇦🇼', usdRate: 1.79),
    CurrencyInfo(code: 'AZN', description: 'Azerbaijanian Manat', flag: '🇦🇿', usdRate: 1.70),
    CurrencyInfo(code: 'BAM', description: 'Convertible Mark', flag: '🇧🇦', usdRate: 1.80),
    CurrencyInfo(code: 'BBD', description: 'Barbados Dollar', flag: '🇧🇧', usdRate: 2.0),
    CurrencyInfo(code: 'BDT', description: 'Taka', flag: '🇧🇩', usdRate: 119.5),
    CurrencyInfo(code: 'BIF', description: 'Burundi Franc', flag: '🇧🇮', usdRate: 2900.0),
    CurrencyInfo(code: 'BMD', description: 'Bermudian Dollar', flag: '🇧🇲', usdRate: 1.0),
    CurrencyInfo(code: 'BND', description: 'Brunei Dollar', flag: '🇧🇳', usdRate: 1.34),
    CurrencyInfo(code: 'BOB', description: 'Boliviano', flag: '🇧🇴', usdRate: 6.91),
    CurrencyInfo(code: 'BSD', description: 'Bahamian Dollar', flag: '🇧🇸', usdRate: 1.0),
    CurrencyInfo(code: 'BTN', description: 'Ngultrum', flag: '🇧🇹', usdRate: 84.5),
    CurrencyInfo(code: 'BWP', description: 'Pula', flag: '🇧🇼', usdRate: 13.5),
    CurrencyInfo(code: 'BYN', description: 'Belarussian Ruble', flag: '🇧🇾', usdRate: 3.27),
    CurrencyInfo(code: 'BZD', description: 'Belize Dollar', flag: '🇧🇿', usdRate: 2.0),
    CurrencyInfo(code: 'CDF', description: 'Congolese Franc', flag: '🇨🇩', usdRate: 2850.0),
    CurrencyInfo(code: 'CRC', description: 'Costa Rican Colon', flag: '🇨🇷', usdRate: 510.0),
    CurrencyInfo(code: 'CUC', description: 'Peso Convertible', flag: '🇨🇺', usdRate: 1.0),
    CurrencyInfo(code: 'CUP', description: 'Cuban Peso', flag: '🇨🇺', usdRate: 24.0),
    CurrencyInfo(code: 'CVE', description: 'Cabo Verde Escudo', flag: '🇨🇻', usdRate: 101.5),
    CurrencyInfo(code: 'DJF', description: 'Djibouti Franc', flag: '🇩🇯', usdRate: 177.7),
    CurrencyInfo(code: 'DOP', description: 'Dominican Peso', flag: '🇩🇴', usdRate: 60.2),
    CurrencyInfo(code: 'DZD', description: 'Algerian Dinar', flag: '🇩🇿', usdRate: 133.5),
    CurrencyInfo(code: 'EGP', description: 'Egyptian Pound', flag: '🇪🇬', usdRate: 49.5),
    CurrencyInfo(code: 'ERN', description: 'Nakfa', flag: '🇪🇷', usdRate: 15.0),
    CurrencyInfo(code: 'ETB', description: 'Ethiopian Birr', flag: '🇪🇹', usdRate: 122.0),
    CurrencyInfo(code: 'FJD', description: 'Fiji Dollar', flag: '🇫🇯', usdRate: 2.26),
    CurrencyInfo(code: 'FKP', description: 'Falkland Islands Pound', flag: '🇫🇰', usdRate: 0.79),
    CurrencyInfo(code: 'GEL', description: 'Lari', flag: '🇬🇪', usdRate: 2.72),
    CurrencyInfo(code: 'GGP', description: 'Guernsey Pound', flag: '🇬🇬', usdRate: 0.79),
    CurrencyInfo(code: 'GHS', description: 'Ghana Cedi', flag: '🇬🇭', usdRate: 16.0),
    CurrencyInfo(code: 'GIP', description: 'Gibraltar Pound', flag: '🇬🇮', usdRate: 0.79),
    CurrencyInfo(code: 'GMD', description: 'Dalasi', flag: '🇬🇲', usdRate: 71.0),
    CurrencyInfo(code: 'GNF', description: 'Guinean Franc', flag: '🇬🇳', usdRate: 8600.0),
    CurrencyInfo(code: 'GTQ', description: 'Quetzal', flag: '🇬🇹', usdRate: 7.72),
    CurrencyInfo(code: 'GYD', description: 'Guyana Dollar', flag: '🇬🇾', usdRate: 209.0),
    CurrencyInfo(code: 'HTG', description: 'Gourde', flag: '🇭🇹', usdRate: 131.0),
    CurrencyInfo(code: 'IMP', description: 'Manx Pound', flag: '🇮🇲', usdRate: 0.79),
    CurrencyInfo(code: 'IQD', description: 'Iraqi Dinar', flag: '🇮🇶', usdRate: 1310.0),
    CurrencyInfo(code: 'IRR', description: 'Iranian Rial', flag: '🇮🇷', usdRate: 42000.0),
    CurrencyInfo(code: 'ISK', description: 'Iceland Krona', flag: '🇮🇸', usdRate: 137.0),
    CurrencyInfo(code: 'JEP', description: 'Jersey Pound', flag: '🇯🇪', usdRate: 0.79),
    CurrencyInfo(code: 'JOD', description: 'Jordanian Dinar', flag: '🇯🇴', usdRate: 0.709),
    CurrencyInfo(code: 'KES', description: 'Kenyan Shilling', flag: '🇰🇪', usdRate: 129.0),
    CurrencyInfo(code: 'KGS', description: 'Som', flag: '🇰🇬', usdRate: 86.5),
    CurrencyInfo(code: 'KHR', description: 'Riel', flag: '🇰🇭', usdRate: 4050.0),
    CurrencyInfo(code: 'KMF', description: 'Comoro Franc', flag: '🇰🇲', usdRate: 452.0),
    CurrencyInfo(code: 'KPW', description: 'North Korean Won', flag: '🇰🇵', usdRate: 900.0),
    CurrencyInfo(code: 'KYD', description: 'Cayman Islands Dollar', flag: '🇰🇾', usdRate: 0.83),
    CurrencyInfo(code: 'KZT', description: 'Tenge', flag: '🇰🇿', usdRate: 495.0),
    CurrencyInfo(code: 'LAK', description: 'Kip', flag: '🇱🇦', usdRate: 21900.0),
    CurrencyInfo(code: 'LBP', description: 'Lebanese Pound', flag: '🇱🇧', usdRate: 89500.0),
    CurrencyInfo(code: 'LRD', description: 'Liberian Dollar', flag: '🇱🇷', usdRate: 192.0),
    CurrencyInfo(code: 'LSL', description: 'Loti', flag: '🇱🇸', usdRate: 18.0),
    CurrencyInfo(code: 'LYD', description: 'Libyan Dinar', flag: '🇱🇾', usdRate: 4.86),
    CurrencyInfo(code: 'MAD', description: 'Moroccan Dirham', flag: '🇲🇦', usdRate: 9.95),
    CurrencyInfo(code: 'MDL', description: 'Moldovan Leu', flag: '🇲🇩', usdRate: 18.1),
    CurrencyInfo(code: 'MGA', description: 'Malagasy Ariary', flag: '🇲🇬', usdRate: 4650.0),
    CurrencyInfo(code: 'MKD', description: 'Denar', flag: '🇲🇰', usdRate: 56.6),
    CurrencyInfo(code: 'MMK', description: 'Kyat', flag: '🇲🇲', usdRate: 2100.0),
    CurrencyInfo(code: 'MNT', description: 'Tugrik', flag: '🇲🇳', usdRate: 3400.0),
    CurrencyInfo(code: 'MRU', description: 'Ouguiya', flag: '🇲🇷', usdRate: 39.8),
    CurrencyInfo(code: 'MUR', description: 'Mauritius Rupee', flag: '🇲🇺', usdRate: 46.5),
    CurrencyInfo(code: 'MVR', description: 'Rufiyaa', flag: '🇲🇻', usdRate: 15.4),
    CurrencyInfo(code: 'MWK', description: 'Kwacha', flag: '🇲🇼', usdRate: 1735.0),
    CurrencyInfo(code: 'MZN', description: 'Mozambique Metical', flag: '🇲🇿', usdRate: 63.9),
    CurrencyInfo(code: 'NAD', description: 'Namibia Dollar', flag: '🇳🇦', usdRate: 18.0),
    CurrencyInfo(code: 'NGN', description: 'Naira', flag: '🇳🇬', usdRate: 1650.0),
    CurrencyInfo(code: 'NPR', description: 'Nepalese Rupee', flag: '🇳🇵', usdRate: 135.2),
    CurrencyInfo(code: 'PEN', description: 'Nuevo Sol', flag: '🇵🇪', usdRate: 3.77),
    CurrencyInfo(code: 'PGK', description: 'Kina', flag: '🇵🇬', usdRate: 3.96),
    CurrencyInfo(code: 'PKR', description: 'Pakistan Rupee', flag: '🇵🇰', usdRate: 278.0),
    CurrencyInfo(code: 'RSD', description: 'Serbian Dinar', flag: '🇷🇸', usdRate: 108.0),
    CurrencyInfo(code: 'RWF', description: 'Rwanda Franc', flag: '🇷🇼', usdRate: 1370.0),
    CurrencyInfo(code: 'SBD', description: 'Solomon Islands Dollar', flag: '🇸🇧', usdRate: 8.45),
    CurrencyInfo(code: 'SCR', description: 'Seychelles Rupee', flag: '🇸🇨', usdRate: 14.0),
    CurrencyInfo(code: 'SDG', description: 'Sudanese Pound', flag: '🇸🇩', usdRate: 600.0),
    CurrencyInfo(code: 'SHP', description: 'Saint Helena Pound', flag: '🇸🇭', usdRate: 0.79),
    CurrencyInfo(code: 'SLL', description: 'Leone', flag: '🇸🇱', usdRate: 22500.0),
    CurrencyInfo(code: 'SOS', description: 'Somali Shilling', flag: '🇸🇴', usdRate: 571.0),
    CurrencyInfo(code: 'SRD', description: 'Surinam Dollar', flag: '🇸🇷', usdRate: 35.0),
    CurrencyInfo(code: 'SSP', description: 'South Sudanese Pound', flag: '🇸🇸', usdRate: 3500.0),
    CurrencyInfo(code: 'STD', description: 'Principe Dobra', flag: '🇸🇹', usdRate: 22500.0),
    CurrencyInfo(code: 'SVC', description: 'El Salvador Colon', flag: '🇸🇻', usdRate: 8.75),
    CurrencyInfo(code: 'SYP', description: 'Syrian Pound', flag: '🇸🇾', usdRate: 13000.0),
    CurrencyInfo(code: 'SZL', description: 'Lilangeni', flag: '🇸🇿', usdRate: 18.0),
    CurrencyInfo(code: 'TJS', description: 'Somoni', flag: '🇹🇯', usdRate: 10.65),
    CurrencyInfo(code: 'TMT', description: 'Turkmenistan New Manat', flag: '🇹🇲', usdRate: 3.5),
    CurrencyInfo(code: 'TND', description: 'Tunisian Dinar', flag: '🇹🇳', usdRate: 3.13),
    CurrencyInfo(code: 'TOP', description: 'Pa’anga', flag: '🇹🇴', usdRate: 2.36),
    CurrencyInfo(code: 'TTD', description: 'Trinidad and Tobago Dollar', flag: '🇹🇹', usdRate: 6.78),
    CurrencyInfo(code: 'TZS', description: 'Tanzanian Shilling', flag: '🇹🇿', usdRate: 2680.0),
    CurrencyInfo(code: 'UAH', description: 'Hryvnia', flag: '🇺🇦', usdRate: 41.3),
    CurrencyInfo(code: 'UGX', description: 'Uganda Shilling', flag: '🇺🇬', usdRate: 3680.0),
    CurrencyInfo(code: 'UZS', description: 'Uzbekistan Som', flag: '🇺🇿', usdRate: 12800.0),
    CurrencyInfo(code: 'VEF', description: 'Bolivar', flag: '🇻🇪', usdRate: 46.0),
    CurrencyInfo(code: 'VUV', description: 'Vatu', flag: '🇻🇺', usdRate: 120.0),
    CurrencyInfo(code: 'WST', description: 'Tala', flag: '🇼🇸', usdRate: 2.75),
    CurrencyInfo(code: 'XPF', description: 'CFP Franc', flag: '🇵🇫', usdRate: 110.0),
    CurrencyInfo(code: 'YER', description: 'Yemeni Rial', flag: '🇾🇪', usdRate: 250.0),
    CurrencyInfo(code: 'ZAR', description: 'Rand', flag: '🇿🇦', usdRate: 18.0),
    CurrencyInfo(code: 'ZMW', description: 'Zambian Kwacha', flag: '🇿🇲', usdRate: 27.0),
    CurrencyInfo(code: 'ZWL', description: 'Zimbabwe Dollar', flag: '🇿🇼', usdRate: 322.0),
    // 5 Cryptocurrencies
    CurrencyInfo(code: 'BTC', description: 'Bitcoin', flag: '₿', usdRate: 0.0000105, isCrypto: true),
    CurrencyInfo(code: 'ETH', description: 'Ethereum', flag: 'Ξ', usdRate: 0.00029, isCrypto: true),
    CurrencyInfo(code: 'XRP', description: 'Ripple', flag: '✕', usdRate: 0.72, isCrypto: true),
    CurrencyInfo(code: 'LTC', description: 'Litecoin', flag: 'Ł', usdRate: 0.0105, isCrypto: true),
    CurrencyInfo(code: 'DASH', description: 'Dash', flag: 'Đ', usdRate: 0.032, isCrypto: true),
  ];

  final Map<String, double> _rates = {
    for (final c in defaultCurrencies) c.code: c.usdRate,
  };

  DateTime? lastUpdated;

  Map<String, double> get rates => Map.unmodifiable(_rates);

  void loadCachedRates(Map<String, dynamic>? savedRates, String? updatedIso) {
    if (savedRates != null) {
      for (final entry in savedRates.entries) {
        final v = entry.value;
        if (v is num && v > 0) {
          _rates[entry.key.toUpperCase()] = v.toDouble();
        }
      }
    }
    if (updatedIso != null && updatedIso.isNotEmpty) {
      lastUpdated = DateTime.tryParse(updatedIso);
    }
  }

  static final Map<String, String> symbolAliases = {
    '€': 'EUR',
    '£': 'GBP',
    '¥': 'JPY',
    '₹': 'INR',
    '₩': 'KRW',
    '₽': 'RUB',
    '฿': 'THB',
    '₫': 'VND',
    '₪': 'ILS',
    '₱': 'PHP',
    '₺': 'TRY',
    '₴': 'UAH',
    '₦': 'NGN',
    '₿': 'BTC',
    '\$': 'USD',
  };

  static const Map<String, String> codeToSymbol = {
    'INR': '₹',
    'USD': '\$',
    'EUR': '€',
    'GBP': '£',
    'JPY': '¥',
    'CNY': '¥',
    'KRW': '₩',
    'RUB': '₽',
    'THB': '฿',
    'VND': '₫',
    'ILS': '₪',
    'PHP': '₱',
    'TRY': '₺',
    'UAH': '₴',
    'NGN': '₦',
    'BDT': '৳',
    'AED': 'د.إ',
    'SAR': '﷼',
    'QAR': 'QR',
    'OMR': 'OMR',
    'KWD': 'KD',
    'BHD': 'BD',
    'CHF': 'CHF',
    'AUD': 'A\$',
    'CAD': 'C\$',
    'SGD': 'S\$',
    'HKD': 'HK\$',
    'NZD': 'NZ\$',
    'TWD': 'NT\$',
    'MYR': 'RM',
    'IDR': 'Rp',
    'ZAR': 'R',
    'BRL': 'R\$',
    'MXN': 'MX\$',
    'ARS': 'AR\$',
    'CLP': 'CL\$',
    'COP': 'CO\$',
    'PKR': 'Rs',
    'LKR': 'Rs',
    'NPR': 'Rs',
    'PLN': 'zł',
    'CZK': 'Kč',
    'HUF': 'Ft',
    'RON': 'lei',
    'SEK': 'kr',
    'NOK': 'kr',
    'DKK': 'kr',
    'EGP': 'E£',
    'BTC': '₿',
    'ETH': 'Ξ',
    'XRP': '✕',
    'LTC': 'Ł',
    'DASH': 'Đ',
  };

  static const Set<String> _indianGroupingCurrencies = {
    'INR',
    'BDT',
    'NPR',
    'PKR',
    'LKR',
  };

  static const Set<String> _europeanDotCommaCurrencies = {
    'EUR',
    'BRL',
    'ARS',
    'CLP',
    'COP',
    'DKK',
    'NOK',
    'IDR',
    'TRY',
    'VND',
    'HRK',
    'BGN',
    'RON',
  };

  static const Set<String> _spaceCommaCurrencies = {
    'CHF',
    'SEK',
    'PLN',
    'CZK',
    'HUF',
    'RUB',
    'UAH',
  };

  static String symbolForCode(String code) {
    final clean = code.trim().toUpperCase();
    if (clean.isEmpty || clean == 'NONE') return '';
    if (kIsWeb) {
      // Avoid Arabic/Indic glyphs on Web until fallback fonts finish loading.
      const webSafeOverrides = {
        'AED': 'AED',
        'SAR': 'SAR',
        'BDT': 'Tk',
      };
      if (webSafeOverrides.containsKey(clean)) {
        return webSafeOverrides[clean]!;
      }
    }
    return codeToSymbol[clean] ?? clean;
  }

  static ResultDisplayFormat displayFormatForCurrency(String code) {
    final clean = code.trim().toUpperCase();
    if (_indianGroupingCurrencies.contains(clean)) {
      return ResultDisplayFormat.indianCommaDot;
    }
    if (_europeanDotCommaCurrencies.contains(clean)) {
      return ResultDisplayFormat.dotComma;
    }
    if (_spaceCommaCurrencies.contains(clean)) {
      return ResultDisplayFormat.spaceComma;
    }
    return ResultDisplayFormat.commaDot;
  }

  static String formatWithSymbol(String numberStr, String symbol) {
    if (symbol.isEmpty || numberStr.isEmpty) return numberStr;
    final neg = numberStr.startsWith('-');
    final body = neg ? numberStr.substring(1) : numberStr;
    final needsSpace = RegExp(r'[A-Za-z0-9\u0600-\u06FF]').hasMatch(symbol);
    final joined = needsSpace ? '$symbol $body' : '$symbol$body';
    return neg ? '-$joined' : joined;
  }

  static CurrencyInfo? findByCode(String code) {
    final clean = code.trim().toUpperCase();
    for (final c in defaultCurrencies) {
      if (c.code == clean) return c;
    }
    return null;
  }

  static List<CurrencyInfo> orderedForSelection() {
    const priorityOrder = [
      'INR',
      'USD',
      'EUR',
      'GBP',
      'AED',
      'SAR',
      'JPY',
      'SGD',
      'AUD',
      'CAD',
      'CNY',
      'CHF',
    ];
    final byCode = {for (final c in defaultCurrencies) c.code: c};
    final out = <CurrencyInfo>[];
    final seen = <String>{};
    for (final code in priorityOrder) {
      final c = byCode[code];
      if (c != null) {
        out.add(c);
        seen.add(code);
      }
    }
    for (final c in defaultCurrencies) {
      if (seen.add(c.code)) out.add(c);
    }
    return out;
  }

  bool isKnownCurrencyToken(String token) {
    final trimmed = token.trim();
    if (symbolAliases.containsKey(trimmed)) return true;
    return _rates.containsKey(trimmed.toUpperCase());
  }

  String? resolveCode(String token) {
    final trimmed = token.trim();
    if (symbolAliases.containsKey(trimmed)) return symbolAliases[trimmed];
    final upper = trimmed.toUpperCase();
    if (_rates.containsKey(upper)) return upper;
    return null;
  }

  double? convert(double amount, String fromToken, String toToken) {
    final fromCode = resolveCode(fromToken);
    final toCode = resolveCode(toToken);
    if (fromCode == null || toCode == null) return null;
    final fromRate = _rates[fromCode];
    final toRate = _rates[toCode];
    if (fromRate == null || toRate == null || fromRate == 0) return null;
    final usdAmount = amount / fromRate;
    return usdAmount * toRate;
  }

  Future<bool> fetchLiveRates() async {
    bool updatedAny = false;
    try {
      final resp = await http
          .get(Uri.parse('https://open.er-api.com/v6/latest/USD'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final jsonMap = json.decode(resp.body) as Map<String, dynamic>;
        final ratesMap = jsonMap['rates'] as Map<String, dynamic>?;
        if (ratesMap != null) {
          for (final entry in ratesMap.entries) {
            final v = entry.value;
            if (v is num && v > 0) {
              _rates[entry.key.toUpperCase()] = v.toDouble();
            }
          }
          updatedAny = true;
        }
      }
    } catch (_) {}

    try {
      final cryptoResp = await http
          .get(Uri.parse(
              'https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,ethereum,ripple,litecoin,dash&vs_currencies=usd'))
          .timeout(const Duration(seconds: 8));
      if (cryptoResp.statusCode == 200) {
        final data = json.decode(cryptoResp.body) as Map<String, dynamic>;
        void setCrypto(String id, String code) {
          final entry = data[id] as Map<String, dynamic>?;
          final usdPrice = entry?['usd'];
          if (usdPrice is num && usdPrice > 0) {
            _rates[code] = 1.0 / usdPrice.toDouble();
          }
        }

        setCrypto('bitcoin', 'BTC');
        setCrypto('ethereum', 'ETH');
        setCrypto('ripple', 'XRP');
        setCrypto('litecoin', 'LTC');
        setCrypto('dash', 'DASH');
        updatedAny = true;
      }
    } catch (_) {}

    if (updatedAny) {
      lastUpdated = DateTime.now();
    }
    return updatedAny;
  }
}
