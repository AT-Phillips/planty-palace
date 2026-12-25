import 'package:flutter/material.dart';

import '../services/geocoding_service.dart';
import '../services/location_preferences.dart';
import '../services/unit_preferences.dart';
import '../services/weather_service.dart';
import '../styles/app_theme.dart';
import 'app_bottom_sheet.dart';
import 'inset_group.dart';
import 'primitives.dart';
import '../styles/thicket_icons.dart';

/// Maps an OpenWeatherMap icon code (e.g. "10d") to a Material icon. Shared by
/// the compact WeatherCard and the detail sheet so they stay in sync.
IconData weatherIconData(String owmIconCode) {
  if (owmIconCode.length < 2) return Icons.cloud_outlined;
  final code = owmIconCode.substring(0, 2);
  final isNight = owmIconCode.endsWith('n');
  switch (code) {
    case '01':
      return isNight ? ThicketIcons.moon : ThicketIcons.sun;
    case '02':
    case '03':
    case '04':
      return Icons.cloud_outlined;
    case '09':
    case '10':
      return ThicketIcons.water;
    case '11':
      return Icons.thunderstorm_outlined;
    case '13':
      return Icons.ac_unit_outlined;
    case '50':
      return Icons.blur_on;
    default:
      return Icons.cloud_outlined;
  }
}

/// Local weather in a bottom sheet: current conditions, location and units.
Future<void> showWeatherDetailSheet(BuildContext context) =>
    showAppSheet<void>(context, builder: (_) => const _WeatherDetailSheet());

class _WeatherDetailSheet extends StatefulWidget {
  const _WeatherDetailSheet();

  @override
  State<_WeatherDetailSheet> createState() => _WeatherDetailSheetState();
}

class _WeatherDetailSheetState extends State<_WeatherDetailSheet> {
  final _cityController = TextEditingController();
  final _geocoding = GeocodingService();
  List<GeocodingResult> _results = [];
  bool _searching = false;
  bool _searched = false;

  /// Asked for a location and still have no weather to show for it.
  bool _failed = false;

  WeatherStore get _store => WeatherStore.instance;

  /// Shows the weather for the location just chosen.
  Future<void> _refresh() async {
    setState(() => _failed = false);
    await _store.refresh(ask: true);
    if (mounted) setState(() => _failed = _store.weather.value == null);
  }

  @override
  void dispose() {
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _searchCity() async {
    final query = _cityController.text.trim();
    if (query.isEmpty) return;

    setState(() => _searching = true);
    final results = await _geocoding.searchCity(query);
    if (!mounted) return;
    setState(() {
      _results = results;
      _searching = false;
      _searched = true;
    });
  }

  Future<void> _selectResult(GeocodingResult result) async {
    await LocationPreferences.instance.setManualLocation(
      lat: result.lat,
      lon: result.lon,
      label: result.displayLabel,
    );
    if (!mounted) return;
    setState(() {
      _results = [];
      _searched = false;
      _cityController.clear();
    });
    await _refresh();
  }

  Future<void> _useDeviceLocation() async {
    await LocationPreferences.instance.useDeviceLocation();
    if (mounted) await _refresh();
  }

  String _locationLabel() {
    final prefs = LocationPreferences.instance;
    if (prefs.useGps.value) return 'Using your current location';
    return prefs.manualLabel.value ?? 'Manual location';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weather = _store.weather.value;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Weather',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (weather != null) ...[
                ValueListenableBuilder<bool>(
                  valueListenable: UnitPreferences.instance.useMetric,
                  builder: (context, useMetric, _) {
                    final temp =
                        useMetric
                            ? weather.tempCelsius
                            : weather.tempFahrenheit;
                    final unit = useMetric ? '°C' : '°F';
                    return Row(
                      children: [
                        Icon(
                          weatherIconData(weather.iconCode),
                          color: scheme.primary,
                          size: 56,
                        ),
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${temp.round()}$unit',
                              style: const TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              weather.condition,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: ValueListenableBuilder<bool>(
                    valueListenable: LocationPreferences.instance.useGps,
                    builder:
                        (context, useGps, _) => ValueListenableBuilder<String?>(
                          valueListenable:
                              LocationPreferences.instance.manualLabel,
                          builder:
                              (context, manualLabel, _) => Row(
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 18,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _locationLabel(),
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                        ),
                  ),
                ),
              ] else ...[
                Padding(
                  padding: const EdgeInsets.only(right: 12, top: 4, bottom: 8),
                  child: Row(
                    children: [
                      Icon(
                        Icons.location_off_outlined,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _failed
                              ? "Couldn't get the weather there. If location "
                                  'is turned off for Thicket, search for your '
                                  'city instead.'
                              : 'Choose where your plants are to see the '
                                  'weather there.',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Text(
                'Location',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _useDeviceLocation,
                icon: const Icon(Icons.my_location),
                label: const Text('Use my current location'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cityController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _searchCity(),
                      decoration: const InputDecoration(
                        hintText: 'Or search for a city',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _searching ? null : _searchCity,
                    icon: const Icon(ThicketIcons.explore),
                  ),
                ],
              ),
              if (_searching)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator.adaptive()),
                ),
              if (!_searching && _searched && _results.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No matching cities found.'),
                ),
              for (final result in _results)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    bordered: true,
                    onTap: () => _selectResult(result),
                    child: AppRow(
                      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
                      leading: Icon(
                        Icons.location_on_outlined,
                        size: 19,
                        color: context.palette.fern,
                      ),
                      title: result.displayLabel,
                      chevron: true,
                    ),
                  ),
                ),
              Gap.md,
              InsetGroup(
                margin: EdgeInsets.zero,
                dividerIndent: 56,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: UnitPreferences.instance.useMetric,
                    builder: (context, useMetric, _) {
                      return InsetRow(
                        icon: Icons.straighten_outlined,
                        title: 'Unit system',
                        value: useMetric ? 'Metric' : 'Imperial',
                        onTap:
                            () => UnitPreferences.instance.setUseMetric(
                              !useMetric,
                            ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
