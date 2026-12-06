export function playDamageSound(context: AudioContext, volume: number) {
  if (context.state !== 'running' || volume <= 0) return;

  const buffer = context.createBuffer(1, Math.ceil(context.sampleRate * 0.48), context.sampleRate);
  const samples = buffer.getChannelData(0);
  let phase = 0;
  let filteredNoise = 0;

  for (let index = 0; index < samples.length; index++) {
    const time = index / context.sampleRate;
    const noise = 2 * Math.random() - 1;
    filteredNoise += 0.12 * (noise - filteredNoise);
    phase += 2 * Math.PI * (38 + 105 * Math.exp(-time * 22)) / context.sampleRate;

    const crack = (noise - filteredNoise) * Math.exp(-time * 85) * 0.31;
    const blast = (0.62 * Math.sin(phase) + 0.13 * filteredNoise) * Math.exp(-time * 13);
    const tail = Math.max(0, 1 - time / 0.48);
    samples[index] = (crack + blast) * Math.min(1, time * 550) * tail;
  }

  const source = context.createBufferSource();
  const gain = context.createGain();
  source.buffer = buffer;
  gain.gain.value = volume / 100;
  source.connect(gain).connect(context.destination);
  source.onended = () => {
    source.disconnect();
    gain.disconnect();
  };
  source.start();
}
