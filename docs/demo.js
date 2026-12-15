'use strict';

// Only synthesize the same fixed line used by Buddy's Preview button.
const synth = window.speechSynthesis;
const demo = document.querySelector('#demo');
const panel = document.querySelector('#panel');
const button = document.querySelector('#play');
const label = button.querySelector('span');
const symbol = document.querySelector('#symbol');
const statusLine = document.querySelector('#status');
const transcript = document.querySelector('.transcript');
const wave = document.querySelector('#wave');
const line = transcript.querySelector('p').textContent;
const readyMessage = 'Real app screens. Audio uses a local browser voice.';
let current = null;
let timer;

for (let i = 0; i < 59; i++) {
  const bar = document.createElement('i');
  const n = Math.min(i, 58 - i);
  bar.style.height = (5 + 48 * Math.abs(Math.cos(n * .78) * Math.sin(n * .29))) + '%';
  bar.style.setProperty('--delay', (-i * .17) + 's');
  wave.append(bar);
}
for (const src of ['playing.png', 'finished.png']) {
  new Image().src = src;
}

function localVoice() {
  if (!synth || !window.SpeechSynthesisUtterance) return;
  const english = synth.getVoices().filter(v => v.localService && /^en([-_]|$)/i.test(v.lang));
  return english.find(v => /^Ava\b/i.test(v.name))
    || english.find(v => v.default)
    || english.find(v => v.lang === 'en-US')
    || english[0];
}

function render(state, message) {
  const playing = state === 'playing';
  panel.src = state + '.png';
  demo.classList.toggle('playing', playing);
  label.textContent = playing ? 'Stop preview' : (localVoice() ? 'Play voice demo' : 'View preview');
  symbol.setAttribute('d', playing ? 'M3 3h14v14H3Z' : 'M4 2L18 10 4 18Z');
  statusLine.textContent = message;
}

function ready() {
  if (loading && !current && !localVoice()) {
    render('idle', 'Looking for a voice on this device…');
    label.textContent = 'Play voice demo';
    return;
  }
  if (current?.waiting && (localVoice() || !loading)) {
    current = null;
    loading = false;
    play();
    return;
  }
  if (current?.waiting) return;
  loading = false;
  if (!current) render('idle', localVoice() ? readyMessage :
    'No local English voice found. Try the captioned preview.');
}

function stop() {
  const active = current;
  current = null;
  clearTimeout(timer);
  if (active?.utterance) synth.cancel();
  ready();
}

function play() {
  if (current) { stop(); return; }
  if (loading && !localVoice()) {
    current = {waiting: true};
    render('playing', 'Waiting for a voice on this device…');
    return;
  }
  const session = {};
  current = session;
  const voice = localVoice();
  const finish = message => {
    if (current !== session) return;
    clearTimeout(timer);
    current = null;
    render('finished', message);
  };
  const captions = () => {
    if (current !== session) return;
    clearTimeout(timer);
    session.utterance = null;
    transcript.open = true;
    render('playing', 'Captioned preview only. Try audio in the Mac app.');
    timer = setTimeout(() => finish('Preview complete. Use Buddy on Mac for audio.'), 6000);
  };
  if (!voice) { captions(); return; }
  const speech = new SpeechSynthesisUtterance(line);
  session.utterance = speech;
  speech.voice = voice;
  speech.lang = voice.lang;
  speech.onend = () => {
    if (session.utterance) finish('Preview finished · ' + voice.name + ' on this device');
  };
  speech.onerror = captions;
  render('playing', 'Browser preview · ' + voice.name + ' on this device');
  timer = setTimeout(() => {
    speech.onend = speech.onerror = null;
    synth.cancel();
    captions();
  }, 16000);
  try { synth.speak(speech); } catch { captions(); }
}

button.hidden = false;
let loading = !!synth && !synth.getVoices().length;
setTimeout(() => {
  if (loading) { loading = false; ready(); }
}, 2500);
button.addEventListener('click', play);
synth?.addEventListener('voiceschanged', ready);
window.addEventListener('pagehide', stop);
document.addEventListener('visibilitychange', () => {
  if (document.hidden && current) stop();
});
ready();
