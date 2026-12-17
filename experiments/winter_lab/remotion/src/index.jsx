import React from 'react';
import {Composition, registerRoot, useCurrentFrame} from 'remotion';
import scene from '../../assets/winter.json';
import {position, lightAlpha} from '../motion.mjs';

const Winter = () => {
  const seconds = useCurrentFrame() / scene.fps;
  return <svg width={scene.width} height={scene.height} viewBox={`0 0 ${scene.width} ${scene.height}`}>
    <defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop stopColor={scene.sky[0]}/><stop offset="1" stopColor={scene.sky[1]}/></linearGradient></defs>
    <rect width={scene.width} height={scene.height} fill="url(#sky)"/>
    {scene.shapes.map((shape, i) => shape.kind === 'polygon'
      ? <polygon key={i} points={shape.points.map(p => p.join(',')).join(' ')} fill={shape.color}/>
      : shape.kind === 'circle'
        ? <circle key={i} cx={shape.x} cy={shape.y} r={shape.r} fill={shape.color}/>
        : <rect key={i} x={shape.x} y={shape.y} width={shape.w} height={shape.h} fill={shape.color}/>)}
    {scene.lights.map((p, i) => <circle key={i} cx={p.x} cy={p.y} r={p.r} fill="#ffdb8c" opacity={lightAlpha(seconds)}/>)}
    {scene.snow.map((p, i) => {const point = position(p, seconds, scene); return <circle key={i} cx={point.x} cy={point.y} r={p.r} fill="#f3f8fc" opacity="0.82"/>;})}
  </svg>;
};
registerRoot(() => <Composition id="Winter" component={Winter} width={scene.width} height={scene.height} fps={scene.fps} durationInFrames={scene.seconds * scene.fps}/>);
