#!/usr/bin/env python3
"""Read KWeather's primary city and cache its Open-Meteo current forecast."""
import configparser
import hashlib
import json
import math
import os
from pathlib import Path
import time
import tempfile
import urllib.parse
import urllib.request


def primary_location(home=None):
    home = Path(home or Path.home())
    config = Path(os.environ.get('XDG_CONFIG_HOME') or home / '.config')
    paths = [config / 'kweather/kweatherrc', home / '.var/app/org.kde.kweather/config/kweather/kweatherrc']
    # Follow whichever installation the user last configured (native or Flatpak).
    def modified(path):
        try:
            return path.stat().st_mtime_ns
        except OSError:
            return 0
    paths.sort(key=modified, reverse=True)
    for path in paths:
        settings = configparser.ConfigParser(interpolation=None, strict=False)
        try:
            settings.read(path)
            locations = []
            for section in settings.sections():
                if not section.startswith('WeatherLocations]['):
                    continue
                value = settings[section]
                try:
                    lat, lon = float(value['latitude']), float(value['longitude'])
                    if not (-90 <= lat <= 90 and -180 <= lon <= 180):
                        continue
                    locations.append((int(value.get('index', 999)), value.get('locationName', 'Weather'), lat, lon))
                except (ValueError, KeyError):
                    continue
            if locations:
                _, city, lat, lon = sorted(locations)[0]
                units = settings.get('General', 'temperatureUnits', fallback='Celsius')
                return dict(city=city, latitude=lat, longitude=lon, fahrenheit=units.lower() == 'fahrenheit', source='KWeather')
        except (OSError, ValueError, KeyError, configparser.Error):
            continue
    return dict(city='Tooele, UT', latitude=40.53078, longitude=-112.29828, fahrenheit=True, source='Fallback')


def conditions(code, day):
    if code == 0: return ('Clear', 'weather-clear' if day else 'weather-clear-night')
    if code in (1, 2): return ('Partly cloudy', 'weather-few-clouds' if day else 'weather-few-clouds-night')
    if code == 3: return ('Cloudy', 'weather-overcast')
    if code in (45, 48): return ('Fog', 'weather-fog')
    if code in (71, 73, 75, 77, 85, 86): return ('Snow', 'weather-snow')
    if code >= 95: return ('Thunderstorms', 'weather-storm')
    return ('Rain', 'weather-showers')


def forecast():
    location = primary_location()
    key = hashlib.sha256(json.dumps(location, sort_keys=True).encode()).hexdigest()[:20]
    cache_root = Path(os.environ.get('XDG_CACHE_HOME') or Path.home() / '.cache') / 'sequoia-clock'
    cache = cache_root / (key + '.json')
    saved = {}
    try:
        saved = json.loads(cache.read_text())
        if 0 <= time.time() - saved['fetched'] < 900 and 'hourly' in saved:
            return saved
    except (OSError, ValueError, KeyError, TypeError):
        saved = {}
    query = urllib.parse.urlencode(dict(latitude=location['latitude'], longitude=location['longitude'],
        current='temperature_2m,weather_code,is_day', hourly='temperature_2m,weather_code,is_day', daily='temperature_2m_max,temperature_2m_min',
        temperature_unit='fahrenheit' if location['fahrenheit'] else 'celsius', forecast_days=2, timezone='auto'))
    try:
        request = urllib.request.Request('https://api.open-meteo.com/v1/forecast?' + query,
                                         headers={'User-Agent': 'SequoiaClock/1.0'})
        with urllib.request.urlopen(request, timeout=8) as response:
            data = json.load(response)
        current = data['current']
        temperature = float(current['temperature_2m'])
        if not math.isfinite(temperature): raise ValueError('Missing temperature')
        description, icon = conditions(int(current['weather_code']), current['is_day'])
        result = dict(location, temperature=round(temperature), unit='°F' if location['fahrenheit'] else '°C',
            high=round(data['daily']['temperature_2m_max'][0]), low=round(data['daily']['temperature_2m_min'][0]),
            description=description, icon=icon, fetched=time.time(), stale=False)
        hours = data.get('hourly', {})
        result['hourly'] = []
        for index, stamp in enumerate(hours.get('time', [])):
            if stamp < current.get('time', ''):
                continue
            _, hour_icon = conditions(int(hours['weather_code'][index]), hours['is_day'][index])
            result['hourly'].append(dict(hour=int(stamp[11:13]),
                temperature=round(hours['temperature_2m'][index]), icon=hour_icon))
            if len(result['hourly']) == 6:
                break
        cache_root.mkdir(parents=True, exist_ok=True)
        # Concurrent clocks may refresh the same city. Each writer owns its temporary file.
        temporary = None
        try:
            with tempfile.NamedTemporaryFile(mode='w', dir=cache_root, delete=False) as stream:
                temporary = Path(stream.name)
                json.dump(result, stream)
            temporary.replace(cache)
        finally:
            if temporary is not None:
                temporary.unlink(missing_ok=True)
        return result
    except (OSError, ValueError, KeyError, TypeError, IndexError):
        if saved:
            return dict(saved, stale=True)
        return dict(location, error='Weather is temporarily unavailable')


if __name__ == '__main__':
    print(json.dumps(forecast()))
