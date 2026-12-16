"""Export sanitised M8 process/thermal evidence and a standalone measurement plot."""
import argparse
import csv
import json
from pathlib import Path
import statistics

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt


def export(run: Path, output: Path, minimum_seconds: int = 1800):
    report = json.loads((run / 'report.json').read_text(encoding='utf-8'))
    summary = json.loads((run / 'summary.json').read_text(encoding='utf-8'))
    restoration = json.loads((run / 'display-restored.json').read_text(encoding='utf-8'))
    if report.get('binding') != 'WidgetsFlutterBinding':
        raise ValueError('Sustained reports require the normal production Flutter binding.')
    if not restoration or not all(restoration.values()):
        raise ValueError('Device-preference restoration did not pass.')
    if not report['smoke'].get('transparentBottomPanel'):
        raise ValueError('This report predates the transparent bottom panel.')
    samples = [report['before'], *report['samples'], report['after']]
    first = samples[0]
    process = []
    previous = None
    for sample in samples:
        views = sample['views']
        if len(views) != 1 or not views[0]['active'] or views[0]['particles'] != 120:
            raise ValueError('Native view was not continuously active at a process sample.')
        if abs(sample['refreshHz'] - 60) > .5:
            raise ValueError('A refresh sample differed from 60 Hz.')
        cpu = None
        if previous is not None:
            elapsed = sample['elapsedMs'] - previous['elapsedMs']
            if elapsed <= 0 or sample['cpuMs'] < previous['cpuMs']:
                raise ValueError('Process clock or CPU counter is not monotonic.')
            if views[0]['draws'] < previous['views'][0]['draws']:
                raise ValueError('Native draw counter moved backwards.')
            if elapsed >= 500 and views[0]['draws'] == previous['views'][0]['draws']:
                raise ValueError('Native draws did not advance between process samples.')
            # The final snapshot can immediately follow a scheduled sample.
            # Sub-second intervals amplify the process CPU counter's rounding.
            if elapsed >= 1000:
                cpu = 100 * (sample['cpuMs'] - previous['cpuMs']) / elapsed
        process.append({
            'seconds': (sample['elapsedMs'] - first['elapsedMs']) / 1000,
            'cpuPercentOneCoreInterval': cpu,
            'pssMiB': sample['pssKiB'] / 1024,
            'nativeDrawsSinceStart': views[0]['draws'] - first['views'][0]['draws'],
            'refreshHz': sample['refreshHz'],
            'thermalStatus': sample['thermalStatus'],
            **{key + 'MiB': value / 1024 for key, value in sample.get('memoryKiB', {}).items()},
            **{key + 'MiB': sample[key] / 1024 for key in
               ('nativeHeapAllocatedKiB', 'javaHeapUsedKiB', 'javaHeapCommittedKiB') if key in sample},
        })
        previous = sample
    thermals = [json.loads(line) for line in (run / 'thermal.jsonl').read_text(encoding='utf-8').splitlines() if line]
    temperature = []
    for row in thermals:
        sensors = {sensor['name']: sensor['celsius'] for sensor in row['sensors']}
        temperature.append({'seconds': row['seconds'], **{name + 'C': sensors.get(name) for name in ('AP', 'BAT', 'SKIN')}})
    output.mkdir(parents=True, exist_ok=True)
    for name, rows in (('process.csv', process), ('temperature.csv', temperature)):
        if not rows:
            raise ValueError('No measurements available for export.')
        with (output / name).open('w', newline='', encoding='utf-8') as file:
            writer = csv.DictWriter(file, fieldnames=list(rows[0]))
            writer.writeheader()
            writer.writerows(rows)
    fig, axes = plt.subplots(3, 1, figsize=(10, 8), sharex=True, constrained_layout=True)
    minutes = [p['seconds'] / 60 for p in process]
    axes[0].plot(minutes[1:], [p['cpuPercentOneCoreInterval'] for p in process[1:]], color='#386cb0', linewidth=1)
    axes[0].axhline(summary['cpuPercentOneCoreBasis'], color='#777777', linestyle='--', linewidth=.8, label='Whole-run average')
    axes[0].set_ylabel('CPU %\n(one core = 100%)')
    axes[0].legend(loc='upper right', fontsize=8)
    axes[1].plot(minutes, [p['pssMiB'] for p in process], color='#7048a5', linewidth=1.3)
    axes[1].set_ylabel('Process PSS (MiB)')
    for name, color in (('AP', '#d95f02'), ('BAT', '#1b9e77'), ('SKIN', '#7570b3')):
        values = [t for t in temperature if t[name + 'C'] is not None]
        if values:
            axes[2].plot([t['seconds'] / 60 for t in values], [t[name + 'C'] for t in values], label=name, color=color, linewidth=1.3)
    axes[2].set_ylabel('Reported temperature (°C)')
    axes[2].set_xlabel('Active playback time (minutes)')
    axes[2].legend(loc='upper left', ncol=3, fontsize=8)
    for ax in axes:
        ax.grid(alpha=.22)
        ax.spines[['top', 'right']].set_visible(False)
    fig.suptitle('RUFFLE M8 winter hybrid — Galaxy Tab S10+, 60 Hz\nAmbient playback behind transparent raffle controls', fontsize=12)
    fig.savefig(output / 'measurement.png', dpi=160)
    fig.savefig(output / 'measurement.svg')
    plt.close(fig)
    categories = ('graphics', 'native-heap', 'java-heap', 'private-other', 'code', 'stack', 'system')
    category_keys = ['summary.' + name + 'MiB' for name in categories]
    if all(key in process[0] for key in category_keys):
        fig, ax = plt.subplots(figsize=(10, 4.5), constrained_layout=True)
        ax.stackplot(minutes, *[[p[key] for p in process] for key in category_keys],
                     labels=categories, alpha=.85)
        ax.plot(minutes, [p['pssMiB'] for p in process], color='black', linewidth=.8, label='Total PSS')
        ax.set(xlabel='Active playback time (minutes)', ylabel='Android PSS categories (MiB)',
               title='M8 hybrid memory categories — warm-up excluded')
        ax.legend(loc='upper left', ncol=4, fontsize=8)
        fig.savefig(output / 'memory-categories.png', dpi=160)
        fig.savefig(output / 'memory-categories.svg')
        plt.close(fig)
    cpu_intervals = [p['cpuPercentOneCoreInterval'] for p in process if p['cpuPercentOneCoreInterval'] is not None]
    checks = {
        'sampledNativeViewsContinuouslyActive': True,
        'sampledNativeDrawsMonotonicallyAdvance': True,
        'allRefreshSamples60Hz': True,
        'meanNativeDrawHz': process[-1]['nativeDrawsSinceStart'] / process[-1]['seconds'],
        'medianIntervalCpuPercentOneCore': statistics.median(cpu_intervals),
        'maxIntervalCpuPercentOneCore': max(cpu_intervals),
        'devicePreferencesRestored': restoration,
        'flutterTimingWindowFrames': report['timingsWindowFrames'],
        'flutterFrameTimingScope': report['frameTimingScope'],
        'largestThermalSampleGapSeconds': max(
            (b['seconds'] - a['seconds'] for a, b in zip(temperature, temperature[1:])),
            default=0,
        ),
        'first5MinutesMedianPssMiB': statistics.median(
            p['pssMiB'] for p in process if p['seconds'] < 300
        ),
        'last5MinutesMedianPssMiB': statistics.median(
            p['pssMiB'] for p in process if p['seconds'] >= process[-1]['seconds'] - 300
        ),
    }
    tail = [p for p in process if p['seconds'] >= process[-1]['seconds'] - 600]
    xs = [p['seconds'] / 60 for p in tail]
    ys = [p['pssMiB'] for p in tail]
    xm, ym = statistics.mean(xs), statistics.mean(ys)
    denominator = sum((x - xm) ** 2 for x in xs)
    slope = sum((x - xm) * (y - ym) for x, y in zip(xs, ys)) / denominator if denominator else 0
    delta = checks['last5MinutesMedianPssMiB'] - checks['first5MinutesMedianPssMiB']
    checks.update({
        'last10MinutesPssSlopeMiBPerMinute': slope,
        'firstToLast5MinuteMedianDeltaMiB': delta,
        'memoryScreenCriterion': 'Engineering screen fixed before retest: <=5 MiB first/last 5-minute median increase and <=0.2 MiB/min final 10-minute slope after documented warm-up. Not a proof of leak absence.',
        'minimumRequiredSeconds': minimum_seconds,
        'durationAuthority': 'User explicitly shortened #55 sustained interval to 15 minutes' if minimum_seconds == 900 else 'Original 30-minute M8 procedure',
        'memoryScreenPassed': process[-1]['seconds'] >= minimum_seconds and delta <= 5 and slope <= .2,
        'hostCache': report.get('hostCache'),
        'hcppSupported': report.get('hcppSupported'),
        'warmupSeconds': report.get('warmupSeconds', 5),
    })
    if all(key in process[0] for key in category_keys):
        checks['memoryCategoriesMiB'] = {
            name: {'start': process[0][key], 'end': process[-1][key],
                   'sampledMin': min(p[key] for p in process),
                   'sampledMax': max(p[key] for p in process),
                   'final10MinuteSlopeMiBPerMinute': sum(
                       (x - xm) * (p[key] - statistics.mean(q[key] for q in tail))
                       for x, p in zip(xs, tail)) / denominator if denominator else 0}
            for name, key in zip(categories, category_keys)
        }
    (output / 'checks.json').write_text(json.dumps(checks, indent=2) + '\n', encoding='utf-8')
    (output / 'summary.json').write_text(json.dumps(summary, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(checks, indent=2))
    print('Sanitised measurements exported to ' + str(output))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('run', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--minimum-seconds', type=int, choices=(900, 1800), default=1800, help='Use 900 only for the owner-approved shortened #55 run; historical trials retain 1800.')
    args = parser.parse_args()
    export(args.run, args.output, args.minimum_seconds)
