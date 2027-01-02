const byId = id => document.getElementById(id);
const [catalog, search, count, status, title, detail, provider, stage, rail, gear, qualityMenu,
  quality, resolution, expand, playButton, videoPlay, reveal] = [
  'stations', 'search', 'count', 'status', 'now-playing', 'station-detail', 'provider',
  'video-stage', 'channel-rail', 'gear', 'quality-menu', 'quality', 'resolution',
  'expand', 'play', 'video-play', 'reveal',
].map(byId);
const audio = document.querySelector('audio');
const video = document.querySelector('video');
const tabs = [...document.querySelectorAll('[data-type]')];
const mute = byId('mute');
const videoStatus = byId('video-status');

let stations = [];
let matches = [];
let type = 'radio';
let activeStation;
let player;
let playbackRequest = 0;
let hideControls;
let favourites = new Set();

try {
  favourites = new Set(JSON.parse(localStorage.getItem('shashsignal-favourites') || '[]'));
} catch {
  // Favourites still work for the current visit.
}

function setFavourite(station, button) {
  const saved = favourites.has(station.url);
  button.textContent = saved ? '♥' : '♡';
  button.setAttribute('aria-pressed', String(saved));
  button.setAttribute('aria-label', `Favourite ${station.name}`);
}

function markActive() {
  for (const button of [...catalog.querySelectorAll('.station'), ...rail.children]) {
    if (button.station === activeStation) button.setAttribute('aria-current', 'true');
    else button.removeAttribute('aria-current');
  }
}

function describe(station) {
  return [station.region, station.languages, station.section, station.sourceType].filter(Boolean).join(' · ');
}

function belongsToTab(station) {
  if (type === 'radio') return station.kind === 'radio';
  if (type === 'tv') return station.kind === 'tv' || (station.kind === 'provider' && station.live === true);
  if (type === 'favourites') return favourites.has(station.url);
  if (type === 'News') return [station.group, station.section].some(value => /news/i.test(value || ''));
  return [station.group, station.region, station.languages, station.section]
    .some(value => (value || '').toLowerCase().includes(type.toLowerCase()));
}

function render() {
  const query = search.value.trim().toLowerCase();
  matches = stations.filter(station => query
    ? `${station.name} ${describe(station)} ${station.group}`.toLowerCase().includes(query)
    : belongsToTab(station));
  const label = query ? 'Search results' : tabs.find(tab => tab.dataset.type === type).textContent;
  count.textContent = `${label} · ${matches.length}`;
  catalog.replaceChildren(...matches.map(station => {
    const row = document.createElement('li');
    const external = station.kind === 'provider';
    const button = document.createElement(external ? 'a' : 'button');
    const summary = document.createElement('small');
    const heart = document.createElement('button');
    button.className = 'station';
    button.station = station;
    button.textContent = station.name + (external ? ' ↗' : '');
    summary.textContent = describe(station);
    button.append(summary);
    if (external) {
      button.href = station.url;
      button.target = '_blank';
      button.rel = 'noopener noreferrer';
      button.setAttribute('aria-label', `${station.name} — open official viewing site in a new tab`);
    } else {
      button.addEventListener('click', () => selectStation(station));
    }
    heart.className = 'favourite';
    setFavourite(station, heart);
    heart.addEventListener('click', () => {
      if (favourites.has(station.url)) favourites.delete(station.url);
      else favourites.add(station.url);
      try {
        localStorage.setItem('shashsignal-favourites', JSON.stringify([...favourites]));
      } catch {
        // The browser may block local storage.
      }
      setFavourite(station, heart);
      if (type === 'favourites' && !query) render();
    });
    row.append(button, heart);
    return row;
  }));
  const canStep = matches.some(station => station.kind !== 'provider');
  byId('previous').disabled = byId('next').disabled = !canStep;
  markActive();
}

function currentMedia() {
  return activeStation?.kind === 'tv' ? video : audio;
}

function updatePlayButtons() {
  const label = currentMedia().paused ? 'Play' : 'Pause';
  playButton.textContent = videoPlay.textContent = label;
}

function report(message) {
  status.textContent = message;
  videoStatus.textContent = activeStation?.kind === 'tv' && message !== 'Playing live' ? message : '';
}

function updateResolution() {
  resolution.textContent = video.videoHeight ? `Playing at ${video.videoHeight}p` : '';
  if (quality.options.length === 1) {
    resolution.textContent = [resolution.textContent, 'Auto only'].filter(Boolean).join(' · ');
  }
}

function updateQualities() {
  quality.replaceChildren(new Option('Auto', '-1'));
  const byHeight = new Map();
  for (const [index, level] of (player?.levels || []).entries()) {
    if (level.height > 0) byHeight.set(level.height, index);
  }
  for (const [height, index] of [...byHeight].sort(([left], [right]) => right - left)) {
    quality.add(new Option(`${height}p`, String(index)));
  }
  updateResolution();
}

function showControls() {
  stage.classList.remove('controls-hidden');
  clearTimeout(hideControls);
  if (!stage.classList.contains('expanded') || !qualityMenu.hidden || video.paused) return;
  hideControls = setTimeout(() => {
    if (!video.paused && qualityMenu.hidden && !byId('video-panel').querySelector(':focus-visible')) {
      stage.classList.add('controls-hidden');
    }
  }, 3500);
}

function showQuality(open) {
  qualityMenu.hidden = !open;
  gear.setAttribute('aria-expanded', String(open));
  showControls();
}

function syncFullScreen() {
  const expanded = document.fullscreenElement === stage || stage.classList.contains('viewport');
  stage.classList.toggle('expanded', expanded);
  expand.textContent = expanded ? 'Exit full screen' : 'Full screen';
  showControls();
}

async function leaveFullScreen() {
  if (document.fullscreenElement === stage) await document.exitFullscreen();
  stage.classList.remove('viewport');
  syncFullScreen();
}

async function toggleFullScreen() {
  if (stage.classList.contains('expanded')) {
    await leaveFullScreen();
    return;
  }
  try {
    if (!stage.requestFullscreen) throw new Error('Page full screen unavailable');
    await stage.requestFullscreen();
  } catch {
    stage.classList.add('viewport');
  }
  syncFullScreen();
}

function start(media, request) {
  media.play().catch(error => {
    if (request !== playbackRequest || error.name === 'AbortError') return;
    report(error.name === 'NotAllowedError' ? 'Press Play to start.' : 'Playback could not start. Try the provider stream.');
  });
}

function selectStation(station) {
  if (station.kind === 'provider') return;
  const request = ++playbackRequest;
  activeStation = station;
  const media = currentMedia();
  const isTV = media === video;
  player?.destroy();
  player = undefined;
  for (const element of [audio, video]) {
    element.onplaying = element.onerror = null;
    element.pause();
    element.removeAttribute('src');
    element.load();
  }
  showQuality(false);
  if (!isTV && stage.classList.contains('expanded')) void leaveFullScreen();
  stage.hidden = !isTV;
  updateQualities();
  updatePlayButtons();
  markActive();
  title.textContent = station.name;
  detail.textContent = describe(station);
  const playbackURL = isTV ? (station.macPlaybackURL || station.url) : station.url;
  provider.href = playbackURL;
  provider.hidden = false;
  const address = new URL(playbackURL);
  const secure = address.protocol === 'https:';
  playButton.disabled = videoPlay.disabled = !secure;
  if (!secure) {
    report('This provider uses HTTP. Open its stream directly to try playback.');
    return;
  }

  const unavailable = 'This stream couldn’t play in your browser. Try the provider stream.';
  report('Connecting to the station…');
  media.onplaying = () => report('Playing live');
  media.onerror = () => report(unavailable);
  const isHls = /\.m3u8(?:$|\?)/i.test(address.href);
  const nativeHls = media.canPlayType('application/vnd.apple.mpegurl');
  if (isHls && window.Hls?.isSupported() && (isTV || !nativeHls)) {
    player = new window.Hls();
    player.on(window.Hls.Events.ERROR, (_event, error) => {
      if (request !== playbackRequest || !error.fatal) return;
      player.destroy();
      player = undefined;
      updateQualities();
      if (nativeHls) {
        media.src = address.href;
        start(media, request);
      } else {
        report(unavailable);
      }
    });
    player.on(window.Hls.Events.MANIFEST_PARSED, () => {
      if (request !== playbackRequest) return;
      updateQualities();
      start(media, request);
    });
    player.loadSource(address.href);
    player.attachMedia(media);
  } else {
    media.src = address.href;
    start(media, request);
  }
}

function move(direction) {
  const playable = matches.filter(station => station.kind !== 'provider');
  if (!playable.length) return;
  const index = playable.indexOf(activeStation);
  const next = index < 0 ? (direction > 0 ? 0 : playable.length - 1)
    : (index + direction + playable.length) % playable.length;
  selectStation(playable[next]);
}

function togglePlayback() {
  if (!activeStation) return;
  const media = currentMedia();
  if (media.paused) start(media, playbackRequest);
  else media.pause();
}

function buildRail() {
  rail.replaceChildren(...stations.filter(station => station.kind === 'tv').map(station => {
    const button = document.createElement('button');
    button.station = station;
    button.textContent = station.name;
    button.addEventListener('click', () => selectStation(station));
    return button;
  }));
}

async function loadCatalog(filename, kind) {
  const response = await fetch(`../Shared/${filename}.json`);
  if (!response.ok) throw new Error('Station catalog unavailable');
  return (await response.json()).filter(station => /^https?:\/\//i.test(station.url))
    .map(station => ({ ...station, kind }));
}

async function loadOfficialSources() {
  const response = await fetch('./official-sources.json?v=1');
  if (!response.ok) throw new Error('Official viewing directory unavailable');
  return (await response.json()).filter(station => /^https:\/\//i.test(station.url))
    .map(station => ({ ...station, kind: 'provider', sourceType: `Official link · ${station.sourceType}` }));
}

for (const tab of tabs) {
  tab.addEventListener('click', () => {
    type = tab.dataset.type;
    search.value = '';
    for (const button of tabs) button.setAttribute('aria-pressed', String(button === tab));
    render();
    catalog.scrollTop = 0;
  });
}
search.addEventListener('input', render);
playButton.addEventListener('click', togglePlayback);
videoPlay.addEventListener('click', togglePlayback);
mute.addEventListener('click', () => {
  video.muted = !video.muted;
  mute.setAttribute('aria-pressed', String(video.muted));
});
byId('volume').addEventListener('input', event => {
  audio.volume = video.volume = Number(event.target.value);
});
byId('previous').addEventListener('click', () => move(-1));
byId('next').addEventListener('click', () => move(1));
reveal.addEventListener('click', showControls);
reveal.addEventListener('focus', showControls);
stage.addEventListener('pointermove', showControls);
stage.addEventListener('wheel', showControls, { passive: true });
stage.addEventListener('focusout', showControls);
gear.addEventListener('click', () => showQuality(qualityMenu.hidden));
quality.addEventListener('change', () => {
  if (player) player.currentLevel = Number(quality.value);
});
expand.addEventListener('click', toggleFullScreen);
document.addEventListener('fullscreenchange', syncFullScreen);
document.addEventListener('keydown', event => {
  if (event.key !== 'Escape') return;
  if (!qualityMenu.hidden) {
    showQuality(false);
    gear.focus();
  } else if (stage.classList.contains('viewport')) {
    void leaveFullScreen();
    expand.focus();
  }
});
for (const media of [audio, video]) {
  media.addEventListener('play', updatePlayButtons);
  media.addEventListener('pause', updatePlayButtons);
}
video.addEventListener('playing', showControls);
video.addEventListener('pause', showControls);
video.addEventListener('resize', updateResolution);

try {
  const [radio, tv, official] = await Promise.all([loadCatalog('stations', 'radio'), loadCatalog('television', 'tv'),
    loadOfficialSources().catch(error => { console.warn(error); return []; })]);
  stations = [...radio, ...tv, ...official];
  render();
  buildRail();
} catch {
  count.textContent = 'The station list could not load. Try reloading the page.';
}
