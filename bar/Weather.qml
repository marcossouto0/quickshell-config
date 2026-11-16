pragma Singleton

// [cabeçalho] Weather.qml — Clima via Open-Meteo (sem chave) + local via wttr.in/geocoding; cache em ~/.local/state/quickshell/weather.json.
// Intervalos em Config.qml. Usado em: Bar.qml (pílula) e WeatherPanel.qml (popup).

import Quickshell
import Quickshell.Io
import QtQuick

// Weather from Open-Meteo (no API key). Location is resolved once a day via
// wttr.in (IP based). Last result is cached in ~/.local/state/quickshell/weather.json
// so the bar shows it instantly after a reload. Refresh: every 30 min.
Singleton {
  id: root

  property bool available: false
  property bool loading: false
  property bool stale: false
  property real updatedAt: 0
  property string location: ""
  property real lat: 0
  property real lon: 0
  property real locTs: 0

  property var current: ({})
  property var today: ({})
  property var hourly: []
  property var daily: []

  readonly property string cachePath: Config.stateDir + "/weather.json"
  property var _raw: null

  // ---------- WMO code helpers ----------
  function desc(code) {
    const c = Number(code);
    if (c === 0) return "Céu limpo";
    if (c === 1) return "Poucas nuvens";
    if (c === 2) return "Parcialmente nublado";
    if (c === 3) return "Nublado";
    if (c === 45 || c === 48) return "Neblina";
    if (c === 51) return "Garoa fraca";
    if (c === 53) return "Garoa";
    if (c === 55) return "Garoa forte";
    if (c === 56 || c === 57) return "Garoa congelante";
    if (c === 61) return "Chuva fraca";
    if (c === 63) return "Chuva moderada";
    if (c === 65) return "Chuva forte";
    if (c === 66 || c === 67) return "Chuva congelante";
    if (c >= 71 && c <= 77) return "Neve";
    if (c === 80) return "Pancadas fracas";
    if (c === 81) return "Pancadas de chuva";
    if (c === 82) return "Pancadas fortes";
    if (c === 85 || c === 86) return "Pancadas de neve";
    if (c === 95) return "Trovoada";
    if (c === 96 || c === 99) return "Trovoada com granizo";
    return "—";
  }
  function icon(code, isDay) {
    const c = Number(code), d = isDay !== false && isDay !== 0;
    if (c === 0) return d ? "\ue30d" : "\ue32b";
    if (c === 1) return d ? "\ue30c" : "\ue379";
    if (c === 2) return d ? "\ue302" : "\ue37e";
    if (c === 3) return "\ue312";
    if (c === 45 || c === 48) return "\ue313";
    if (c >= 51 && c <= 57) return d ? "\ue30b" : "\ue319";
    if (c >= 61 && c <= 67) return "\ue318";
    if (c >= 71 && c <= 77) return "\ue31a";
    if (c >= 80 && c <= 82) return d ? "\ue308" : "\ue319";
    if (c === 85 || c === 86) return "\ue31a";
    if (c >= 95) return "\ue31d";
    return "\ue33d";
  }
  // "kind" for coloring: sun | cloud | rain | storm | snow | fog
  function kind(code) {
    const c = Number(code);
    if (c <= 1) return "sun";
    if (c <= 3) return "cloud";
    if (c === 45 || c === 48) return "fog";
    if (c >= 71 && c <= 77 || c === 85 || c === 86) return "snow";
    if (c >= 95) return "storm";
    return "rain";
  }
  function uvLabel(uv) {
    const u = Number(uv);
    if (u < 3) return "baixo";
    if (u < 6) return "moderado";
    if (u < 8) return "alto";
    if (u < 11) return "muito alto";
    return "extremo";
  }
  function hhmm(iso) { return iso ? iso.substring(11, 16) : ""; }

  // ---------- parsing ----------
  function apply(d) {
    if (!d || !d.current || !d.daily) return false;
    const cur = d.current;
    root.current = {
      temp: Math.round(cur.temperature_2m),
      feels: Math.round(cur.apparent_temperature),
      humidity: cur.relative_humidity_2m,
      wind: Math.round(cur.wind_speed_10m),
      windDir: cur.wind_direction_10m,
      code: cur.weather_code,
      isDay: cur.is_day === 1,
      precip: cur.precipitation
    };
    const dl = d.daily;
    const days = [];
    for (let i = 0; i < dl.time.length; i++) {
      days.push({
        date: dl.time[i],
        code: dl.weather_code[i],
        max: Math.round(dl.temperature_2m_max[i]),
        min: Math.round(dl.temperature_2m_min[i]),
        rain: dl.precipitation_probability_max ? dl.precipitation_probability_max[i] : 0,
        sunrise: dl.sunrise[i],
        sunset: dl.sunset[i],
        uv: dl.uv_index_max ? dl.uv_index_max[i] : 0
      });
    }
    root.daily = days;
    root.today = days[0] || {};
    // next 12 hours starting at the current hour
    const h = d.hourly, out = [];
    if (h && h.time) {
      const nowKey = (cur.time || "").substring(0, 13);
      let start = 0;
      for (let i = 0; i < h.time.length; i++) if (h.time[i].substring(0, 13) >= nowKey) { start = i; break; }
      for (let i = start; i < Math.min(h.time.length, start + 12); i++)
        out.push({ time: h.time[i], temp: Math.round(h.temperature_2m[i]), code: h.weather_code[i], rain: h.precipitation_probability[i], isDay: h.is_day[i] === 1 });
    }
    root.hourly = out;
    root.available = true;
    return true;
  }

  function saveCache() {
    cacheFile.setText(JSON.stringify({ lat: root.lat, lon: root.lon, location: root.location, locTs: root.locTs, updatedAt: root.updatedAt, data: root._raw }) + "\n");
  }

  function refresh(forceLocation) {
    if (root.loading) return;
    root.loading = true;
    const locOld = Date.now() - root.locTs > 24 * 3600 * 1000;
    if (forceLocation || locOld || (root.lat === 0 && root.lon === 0)) locProc.running = true;
    else fetchForecast();
  }

  function fetchForecast() {
    const url = "https://api.open-meteo.com/v1/forecast?latitude=" + root.lat.toFixed(4) + "&longitude=" + root.lon.toFixed(4)
      + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,wind_direction_10m,is_day,precipitation"
      + "&hourly=temperature_2m,weather_code,precipitation_probability,is_day"
      + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset,uv_index_max"
      + "&timezone=auto&forecast_days=5&forecast_hours=36";
    meteoProc.command = ["curl", "-sf", "-m", "15", url];
    meteoProc.running = true;
  }

  // location (IP based) via wttr.in
  Process {
    id: locProc
    running: false
    command: ["curl", "-sf", "-m", "15", "https://wttr.in/?format=j1"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const a = JSON.parse(text).nearest_area[0];
          root.lat = Number(a.latitude);
          root.lon = Number(a.longitude);
          root._areaName = a.areaName[0].value || "";
          if (!root.location) root.location = root._areaName + (a.region && a.region[0].value ? ", " + a.region[0].value : "");
          root.locTs = Date.now();
        } catch (e) {}
        if (root.lat !== 0 || root.lon !== 0) {
          if (root._areaName) {
            geoProc.command = ["curl", "-sf", "-m", "10", "https://geocoding-api.open-meteo.com/v1/search?count=10&language=pt&name=" + encodeURIComponent(root._areaName)];
            geoProc.running = true;
          } else root.fetchForecast();
        } else { root.loading = false; root.stale = true; retry.start(); }
      }
    }
  }

  property string _areaName: ""
  // wttr.in strips accents ("Pocoes"); look up the proper name nearest to the coordinates
  Process {
    id: geoProc
    running: false
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const rs = JSON.parse(text).results || [];
          let best = null, bd = 1e9;
          for (const r of rs) {
            const dd = Math.abs(r.latitude - root.lat) + Math.abs(r.longitude - root.lon);
            if (dd < bd) { bd = dd; best = r; }
          }
          if (best && bd < 1.0) root.location = best.name + (best.admin1 ? ", " + best.admin1 : "");
        } catch (e) {}
        root.fetchForecast();
      }
    }
  }

  Process {
    id: meteoProc
    running: false
    stdout: StdioCollector {
      onStreamFinished: {
        let ok = false;
        try {
          const d = JSON.parse(text);
          ok = root.apply(d);
          if (ok) { root._raw = d; root.updatedAt = Date.now(); root.stale = false; root.saveCache(); }
        } catch (e) {}
        if (!ok) { root.stale = true; retry.start(); }
        root.loading = false;
      }
    }
    onExited: (code) => { if (code !== 0) { root.loading = false; root.stale = true; retry.start(); } }
  }

  Timer { id: retry; interval: Config.weatherRetry; onTriggered: root.refresh(false) }
  Timer { interval: Config.weatherInterval; running: true; repeat: true; onTriggered: root.refresh(false) }

  Process {
    running: true
    command: ["mkdir", "-p", Quickshell.env("HOME") + "/.local/state/quickshell"]
    onExited: cacheFile.path = root.cachePath
  }

  FileView {
    id: cacheFile
    path: ""
    onLoaded: {
      try {
        const c = JSON.parse(text());
        root.lat = c.lat || 0; root.lon = c.lon || 0;
        root.location = c.location || ""; root.locTs = c.locTs || 0;
        root.updatedAt = c.updatedAt || 0;
        if (c.data && root.apply(c.data)) root._raw = c.data;
      } catch (e) {}
      // refresh now if the cache is older than 30 min
      if (Date.now() - root.updatedAt > 1800000) root.refresh(false);
    }
    onLoadFailed: root.refresh(true)
  }
}
