[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
$planPath = Join-Path $repoRoot 'Research/Architecture/Ruffle-Implementation-Plan-v1.2.md'
$planText = Get-Content -LiteralPath $planPath -Raw
$outputDir = Join-Path $repoRoot 'Research/Planning'
New-Item -ItemType Directory -Path $outputDir -Force | Out-Null

$phaseNames = @('feasibility','foundation','events','raffle','presentation','pilot','ios-parity')
$phaseTitles = @('Feasibility and platform validation','Secure application foundation','Events and guest registration','Durable raffle and recovery','Media and full-screen presentation','Android local pilot','iOS parity and v1 handover')
$exitGates = @(
 'Android encryption, encrypted byte-source playback and capability evidence pass. Physical iOS feasibility remains an explicit separate gate if hardware is unavailable; Android progress does not imply iOS acceptance.',
 'Versioned encrypted schema, secure bootstrap/admin authorisation, typed application shell and restoration lifecycle pass their targeted tests.',
 'Offline create/edit/manage/clone/close/re-open/archive workflows and restricted guest registration pass validation, authorisation and adaptive UI scenarios.',
 'Atomic first Play, secure no-replacement sampling, idempotent draw commit and crash/reveal recovery prove ticket/prize conservation.',
 'Encrypted imported and bundled media, settings, accessible wheel/counter and operator controls preserve committed results under interruptions.',
 'Samsung Galaxy Tab S10+ installed release APK passes offline/security/recovery/accessibility/performance checks and installation/update rehearsal; signed artifact and pilot guide delivered.',
 'Physical iPad equivalents pass applicable security/media/recovery/accessibility criteria; both platform evidence sets, licences, build manifests and v1 handover are complete.'
)
$primaryCodes = @('RE','SE','ME','PL','PL','AP','DA','SE','PL','EV','EV','GU','RA','RA','RA','ME','ME','ME','UX','PL','UX','QA','RE','PL','QA','RE')
$moduleNames = @{AP='app';DA='data';SE='security';EV='events';GU='registration';RA='raffle';ME='media';PL='platform';UX='ux';QA='quality';RE='release'}
$titles = @(
 'Establish toolchains and Galaxy Tab S10+ acceptance baseline',
 'Prove encrypted database and key bootstrap on Android',
 'Prove Android playback from encrypted database chunks',
 'Validate encrypted database and media feasibility on iPad',
 'Measure Galaxy Tab S10+ presentation capabilities and restoration',
 'Create modular application shell and typed contracts',
 'Implement encrypted schema, migrations and database workers',
 'Implement key vault and device-authenticated admin sessions',
 'Implement lifecycle coordination and presentation restoration',
 'Implement event editor, ticket ranges and offline date/location inputs',
 'Implement adaptive event management and lifecycle operations',
 'Implement restricted guest registration and capacity rules',
 'Implement atomic first Play and immutable raffle snapshot',
 'Implement secure sampling and idempotent draw transactions',
 'Implement draw recovery and persistent results',
 'Implement bounded encrypted media import and staging',
 'Implement Android media byte-range bridge and native player',
 'Implement background playlists, settings and bundled assets',
 'Implement adaptive half-wheel and committed winner presentation',
 'Integrate preparation, operator controls and interruptions',
 'Verify adaptive layouts, accessibility and operator rehearsal',
 'Verify Android security, recovery, performance and offline operation',
 'Deliver signed local Android pilot and installation runbook',
 'Implement production iOS security, media and platform adapters',
 'Verify physical iPad parity and platform acceptance',
 'Complete cross-platform release documentation and v1 handover'
)
$milestones = for ($i=0; $i -lt 7; $i++) {
 [pscustomobject]@{id="RUFLE-M$($i+1)"; number=$i+1; phase="P$i"; phaseLabel=$phaseNames[$i]; title="RUFLE-M$($i+1) - $($phaseTitles[$i])"; description=$exitGates[$i]}
}
$acceptance = foreach ($match in [regex]::Matches($planText,'(?m)^\| (AC\d{2}) \| ([^\r\n]+?) \| ([^\r\n]+?) \|$')) {
 [pscustomobject]@{id=$match.Groups[1].Value; text=$match.Groups[2].Value; owners=@([regex]::Matches($match.Groups[3].Value,'WP\d{2}') | ForEach-Object Value)}
}
$workMatches = [regex]::Matches($planText,'(?m)^\| (WP\d{2}) \| (P\d) \| ([^|]+) \| (P\d) \| ([^|]+) \| ([^|]+) \| (\d+)–(\d+) \|$')
if ($workMatches.Count -ne 26) { throw "Expected 26 work packages, found $($workMatches.Count)" }
$phaseCounts = @{}
$workItems = for ($i=0; $i -lt $workMatches.Count; $i++) {
 $match=$workMatches[$i]; $wp=$match.Groups[1].Value; $phase=$match.Groups[2].Value
 $phaseIndex=[int]$phase.Substring(1); $milestone=$milestones[$phaseIndex]
 if (-not $phaseCounts.ContainsKey($phase)) {$phaseCounts[$phase]=0}; $phaseCounts[$phase]++
 $businessId='RUFFLE-{0}-M{1}-{2:d2}' -f $primaryCodes[$i],$milestone.number,$phaseCounts[$phase]
 $min=[int]$match.Groups[7].Value; $max=[int]$match.Groups[8].Value
 $effort=if($max -le 2){'S'}elseif($max -le 4){'M'}else{'L'}
 $platform=if($wp -in @('WP04','WP24','WP25')){'ios'}elseif($wp -in @('WP01','WP02','WP03','WP05','WP17','WP21','WP22','WP23')){'android'}else{'shared'}
 $type=if($phase -eq 'P0'){'spike'}elseif($wp -in @('WP21','WP22','WP25')){'test'}elseif($wp -eq 'WP26'){'docs'}else{'feature'}
 $module=$moduleNames[$primaryCodes[$i]]
 $labels=@("module:$module","phase:$($milestone.phaseLabel)","priority:$($match.Groups[4].Value)","effort:$effort","type:$type","platform:$platform")
 $secondary = switch ($wp) {'WP02' {'data'} 'WP11' {'ux'} 'WP15' {'data'} 'WP17' {'platform'} 'WP18' {'settings'} 'WP19' {'raffle'} 'WP20' {'ux'} 'WP24' {'security';'media'} default {}}
 foreach($extra in $secondary){if("module:$extra" -notin $labels){$labels += "module:$extra"}}
 $acs=@($acceptance | Where-Object {$wp -in $_.owners})
 [pscustomobject]@{workPackage=$wp; id=$businessId; title="$businessId - $($titles[$i])"; summary=$match.Groups[5].Value.Trim(); phase=$phase; phaseLabel=$milestone.phaseLabel; milestoneId=$milestone.id; milestoneNumber=$milestone.number; module=$module; priority=$match.Groups[4].Value; effort=$effort; estimateMin=$min; estimateMax=$max; platform=$platform; type=$type; labels=$labels; dependsOn=@([regex]::Matches($match.Groups[6].Value,'WP\d{2}')|ForEach-Object Value); acceptance=$acs}
}
$ids=@($workItems.id); if(($ids|Select-Object -Unique).Count -ne 26){throw 'Duplicate work IDs'}
$seen=@(); foreach($item in $workItems){foreach($dep in $item.dependsOn){if($dep -notin $seen){throw "Invalid forward/unknown dependency $($item.workPackage): $dep"}}; $seen += $item.workPackage}
$manifest=[pscustomobject]@{version='1.0'; approvedOn='2026-12-09'; owner='4digit314'; repository='Ruffle'; project='Ruffle-Project'; milestones=@($milestones); workItems=@($workItems)}
$manifest | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $outputDir 'Ruffle-Project-Plan-v1.0.json') -Encoding utf8
$lines = [System.Collections.Generic.List[string]]::new()
$lines.Add('# Ruffle: milestone project plan v1.0')
$lines.Add('')
$lines.Add('Implementation plan approved by the user on 9 December 2026. This plan maps the 26 approved work packages to seven repository milestones. First acceptance device: Samsung Galaxy Tab S10+; initial delivery: local Android APK. iOS validation remains required for cross-platform completion.')
$lines.Add('')
$lines.Add('Authoritative scope: [implementation plan](../Architecture/Ruffle-Implementation-Plan-v1.2.md) and [technical design](../Architecture/Ruffle-Technical-Design-v1.2.md). Machine-readable mapping: [project manifest](Ruffle-Project-Plan-v1.0.json). No due dates are invented; estimates are person-days, not calendar commitments. No application work is marked complete by publishing this plan.')
foreach($milestone in $milestones){
 $lines.Add('');$lines.Add("## $($milestone.title)");$lines.Add('');$lines.Add("Exit gate: $($milestone.description)");$lines.Add('')
 $lines.Add('| Work item | Package | Priority | Effort | Days | Depends on |');$lines.Add('|---|---|---|---|---:|---|')
 foreach($item in @($workItems|Where-Object milestoneId -eq $milestone.id)){
  $depText=if($item.dependsOn.Count){($item.dependsOn -join ', ')}else{'None; initially Ready'}
  $lines.Add("| $($item.title) | $($item.workPackage) | $($item.priority) | $($item.effort) | $($item.estimateMin)–$($item.estimateMax) | $depText |")
 }
}
$lines.Add('');$lines.Add('## Tracking rules');$lines.Add('')
$lines.Add('- Business IDs are stable and separate from GitHub issue numbers. Sequence suffixes are unique within each milestone across modules.')
$lines.Add('- WP01 is initially Ready; other items begin in Backlog pending their dependencies. Hardware availability is a setup check, not an invented completed prerequisite.')
$lines.Add('- Labels identify module, phase, priority, effort, type and platform. Project fields mirror priority/module/phase/effort/estimates and dependencies.')
$lines.Add('- GitHub native blocking relationships and readable issue-body links record dependencies. Cross-platform completion requires the iOS gates even if the Android pilot proceeds first.')
$lines.Add('- Full estimate: 64–99 focused engineering days; Android pilot: 53–81 days before contingency. Re-estimate after native media feasibility.')
$lines.Add('- A work item is Done only after its acceptance evidence passes; publication is project setup, not implementation.')
$lines | Set-Content -LiteralPath (Join-Path $outputDir 'Ruffle-Milestone-Project-Plan-v1.0.md') -Encoding utf8
Write-Output "Prepared $($milestones.Count) milestones and $($workItems.Count) work items."
