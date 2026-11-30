#!/usr/bin/env python3
"""Exercise KWeather city changes and offline/cache behavior without network or user writes."""
import importlib.util
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('weather', ROOT / 'widgets/plasmoids/org.sequoia.digitalclock/contents/tools/sidebar-weather.py')
weather = importlib.util.module_from_spec(spec)
spec.loader.exec_module(weather)

class WeatherTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        env = patch.dict(os.environ, {'XDG_CONFIG_HOME': str(self.home / '.config'), 'XDG_CACHE_HOME': str(self.home / '.cache')})
        env.start()
        self.addCleanup(env.stop)
        home = patch.object(Path, 'home', return_value=self.home)
        home.start()
        self.addCleanup(home.stop)

    def config(self, flatpak=False, primary=0):
        path = self.home / ('.var/app/org.kde.kweather/config/kweather/kweatherrc' if flatpak else '.config/kweather/kweatherrc')
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(f'''[General]
temperatureUnits=Fahrenheit
[WeatherLocations][a]
index={primary}
locationName=Tooele
latitude=40.53078
longitude=-112.29828
[WeatherLocations][bad]
latitude=invalid
[WeatherLocations][b]
index={1-primary}
locationName=Grantsville
latitude=40.6
longitude=-112.46
''')
        return path

    def test_primary_changes(self):
        self.assertEqual(weather.primary_location()['city'], 'Tooele, UT')
        self.config(flatpak=True, primary=1)
        self.assertEqual(weather.primary_location()['city'], 'Grantsville')
        self.config()
        self.assertEqual(weather.primary_location()['city'], 'Tooele')
        self.config(primary=1)
        self.assertEqual(weather.primary_location()['city'], 'Grantsville')
        self.assertTrue(weather.primary_location()['fahrenheit'])
        latest = self.config(flatpak=True)
        os.utime(latest, (2000000000, 2000000000))
        self.assertEqual(weather.primary_location()['city'], 'Tooele')

    def test_cache_and_offline(self):
        self.config()
        payload = {'current': {'temperature_2m': 34, 'weather_code': 3, 'is_day': 1, 'time': '2026-11-29T22:15'},
                   'daily': {'temperature_2m_max': [44], 'temperature_2m_min': [29]},
                   'hourly': {'time': ['2026-11-29T22:00', '2026-11-29T23:00', '2026-11-30T00:00'],
                              'temperature_2m': [34, 32, 31], 'weather_code': [3, 3, 0], 'is_day': [0, 0, 0]}}
        with patch.object(weather.urllib.request, 'urlopen', return_value=io.StringIO(json.dumps(payload))) as fetch:
            result = weather.forecast()
            self.assertEqual(result['city'], 'Tooele')
            self.assertEqual(result['temperature'], 34)
            self.assertEqual([h['hour'] for h in result['hourly']], [23, 0])
            self.assertEqual(result['hourly'][1]['icon'], 'weather-clear-night')
            self.assertIn('temperature_unit=fahrenheit', fetch.call_args.args[0].full_url)
        with patch.object(weather.urllib.request, 'urlopen', side_effect=OSError('Offline')) as fetch:
            self.assertEqual(weather.forecast(), result)
            fetch.assert_not_called()
            with patch.object(weather.time, 'time', return_value=result['fetched'] + 901):
                self.assertTrue(weather.forecast()['stale'])
            self.config(primary=1)
            self.assertEqual(weather.forecast()['city'], 'Grantsville')
            self.assertIn('error', weather.forecast())

if __name__ == '__main__':
    unittest.main()
