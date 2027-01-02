const catalog = document.querySelector('#stations');
const search = document.querySelector('#search');
const count = document.querySelector('#count');
const status = document.querySelector('#status');
const title = document.querySelector('#now-playing');
const provider = document.querySelector('#provider');
const audio = document.querySelector('audio');
const video = document.querySelector('video');
const tabs = [...document.querySelectorAll('[data-type]')];

let stations = { radio: [], tv: [] };
let type = 'radio';
let activeStation;
let player;
let playbackRequest = 0;

function render() {
  const query = search.value.trim().toLowerCase();
  const matches = stations[type].filter(station =>
    [station.name, station.region, station.languages, station.section, station.group]
      .join(' ').toLowerCase().includes(query));
  count.textContent = matches.length ? `${matches.length} stations` : 'No stations found.';
  catalog.replaceChildren(...matches.map(station => {
    const row = document.createElement('li');
    const button = document.createElement('button');
    const detail = document.createElement('small');
    button.type = 'button';
    button.textContent = station.name;
    detail.textContent = [station.region, station.languages, station.section].filter(Boolean).join(' · ');
    button.append(detail);
    if (station === activeStation) button.setAttribute('aria-current', 'true');
    button.addEventListener('click', () => {
      catalog.querySelector('[aria-current]')?.removeAttribute('aria-current');
      button.setAttribute('aria-current', 'true');
      play(station, type);
    });
    row.append(button);
    return row;
  }));
}

function play(station, stationType) {
  const request = ++playbackRequest;
  const media = stationType === 'tv' ? video : audio;
  player?.destroy();
  player = undefined;
  for (const element of [audio, video]) {
    element.onplaying = element.onerror = null;
    element.pause();
    element.removeAttribute('src');
    element.load();
    element.hidden = true;
  }

  activeStation = station;
  title.textContent = station.name;
  provider.href = station.url;
  provider.hidden = false;
  const address = new URL(station.url);
  const unavailable = 'This stream couldn’t play in your browser. Try opening the provider stream.';
  if (address.protocol !== 'https:') {
    status.textContent = 'This provider only offers an HTTP stream. Open it directly to try playback.';
    return;
  }

  media.hidden = false;
  status.textContent = 'Connecting to the station…';
  media.onplaying = () => { status.textContent = 'Playing live'; };
  media.onerror = () => { status.textContent = unavailable; };
  const start = () => media.play().catch(error => {
    if (request !== playbackRequest || error.name === 'AbortError') return;
    status.textContent = error.name === 'NotAllowedError' ? 'Press Play to start.' : unavailable;
  });
  if (/\.m3u8(?:$|\?)/i.test(address.href) &&
      !media.canPlayType('application/vnd.apple.mpegurl')) {
    if (!window.Hls?.isSupported()) {
      status.textContent = unavailable;
      return;
    }
    player = new window.Hls();
    player.on(window.Hls.Events.ERROR, (_event, error) => {
      if (error.fatal) status.textContent = unavailable;
    });
    player.on(window.Hls.Events.MANIFEST_PARSED, start);
    player.loadSource(address.href);
    player.attachMedia(media);
  } else {
    media.src = address.href;
    start();
  }
}

async function loadCatalog(filename) {
  const response = await fetch(`../Shared/${filename}.json`);
  if (!response.ok) throw new Error('Station catalog unavailable');
  return (await response.json()).filter(station => /^https?:\/\//i.test(station.url));
}

for (const tab of tabs) {
  tab.addEventListener('click', () => {
    type = tab.dataset.type;
    for (const button of tabs) button.setAttribute('aria-pressed', String(button === tab));
    render();
  });
}
search.addEventListener('input', render);

try {
  const [radio, tv] = await Promise.all([loadCatalog('stations'), loadCatalog('television')]);
  stations = { radio, tv };
  render();
} catch {
  count.textContent = 'The station list could not load. Try reloading the page.';
}
