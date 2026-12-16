export const position = (particle, seconds, scene) => ({
  x: particle.x + particle.drift * Math.sin(2 * Math.PI * (seconds / scene.seconds + particle.phase)),
  y: ((particle.y + seconds / scene.seconds * particle.cycles * (scene.height + 24)) % (scene.height + 24)) - 12,
});
export const lightAlpha = (seconds) => 0.55 + 0.45 * Math.sin(Math.PI * seconds / 5) ** 2;
