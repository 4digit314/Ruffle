[CmdletBinding()]
param([Parameter(Mandatory)][ValidateSet('Foundation','Issues','Tracking','Verify')][string]$Stage)
$ErrorActionPreference='Stop'
$repoRoot=Split-Path $PSScriptRoot -Parent
$manifest=Get-Content -LiteralPath (Join-Path $repoRoot 'Research/Planning/Ruffle-Project-Plan-v1.0.json') -Raw | ConvertFrom-Json
$stateDir=Join-Path $repoRoot '.project-setup'
New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
$repoFull="$($manifest.owner)/$($manifest.repository)"
function GhJson([string[]]$Arguments) {
 $result=& gh @Arguments
 if($LASTEXITCODE -ne 0){throw "GitHub command failed: $($Arguments[0]) $($Arguments[1])"}
 if($result){return (($result -join "`n")|ConvertFrom-Json)}
}
function GhRun([string[]]$Arguments) {
 & gh @Arguments
 if($LASTEXITCODE -ne 0){throw "GitHub command failed: $($Arguments[0]) $($Arguments[1])"}
}
function Api([string]$Endpoint,[string]$Method='GET',$Payload=$null) {
 $arguments=@('api',$Endpoint,'--method',$Method)
 if($null -ne $Payload){
  $payloadPath=Join-Path $stateDir 'api-payload.json'
  $Payload|ConvertTo-Json -Depth 30|Set-Content -LiteralPath $payloadPath -Encoding utf8
  $arguments+=@('--input',$payloadPath)
 }
 GhJson $arguments
}
function Graph([string]$Query,$Variables=@{}) { Api 'graphql' 'POST' @{query=$Query;variables=$Variables} }
$identity=Api 'user'
if($identity.login -ne $manifest.owner){throw "Expected personal account $($manifest.owner); got $($identity.login)"}

if($Stage -eq 'Foundation'){
 $repoOutput=& gh repo view $repoFull --json nameWithOwner,url,visibility 2>$null
 if($LASTEXITCODE -ne 0){GhRun @('repo','create',$repoFull,'--public','--description','Offline tablet raffle app for Android and iOS with encrypted local data and recoverable draws.')}
 $repository=Api "repos/$repoFull"
 if($repository.private -or $repository.owner.type -ne 'User'){throw 'Repository must be public and personal'}
 $projects=GhJson @('project','list','--owner',$manifest.owner,'--limit','100','--format','json')
 $matching=@($projects.projects|Where-Object title -eq $manifest.project)
 if($matching.Count -gt 1){throw 'Ambiguous duplicate project title'}
 $project=if($matching.Count){$matching[0]}else{GhJson @('project','create','--owner',$manifest.owner,'--title',$manifest.project,'--format','json')}
 $projectReadme="Approved Ruffle v1 delivery plan: Android local pilot on Samsung Galaxy Tab S10+, followed by physical iPad parity. Repository: https://github.com/$repoFull. Milestone/business-ID conventions: RUFLE-Mx and RUFFLE-XY-Mn-mm. Only WP01 is initially Ready; publication does not complete implementation. No due dates are promised. Full scope and acceptance criteria are in Research/Architecture and Research/Planning."
 GhRun @('project','edit',"$($project.number)",'--owner',$manifest.owner,'--description','Offline raffle app delivery: encrypted data, durable draws, Android local pilot and iOS parity.','--readme',$projectReadme)
 GhRun @('project','link',"$($project.number)",'--owner',$manifest.owner,'--repo',$repoFull)
 $existingMilestones=@(Api "repos/$repoFull/milestones?state=all&per_page=100")
 $publishedMilestones=@()
 foreach($milestone in $manifest.milestones){
  $found=@($existingMilestones|Where-Object title -eq $milestone.title)
  $remote=if($found.Count){$found[0]}else{Api "repos/$repoFull/milestones" 'POST' @{title=$milestone.title;description=$milestone.description;state='open'}}
  $publishedMilestones += @{id=$milestone.id;number=$remote.number;url=$remote.html_url;title=$remote.title}
  Write-Output "Milestone $($milestone.id) -> $($remote.number)"
 }
 $labelNames=@($manifest.workItems.labels | ForEach-Object {$_}) + @('priority:P2','type:bug')
 $existingLabels=@(Api "repos/$repoFull/labels?per_page=100")
 foreach($label in @($labelNames|Sort-Object -Unique)){
  if($label -in $existingLabels.name){continue}
  $prefix=$label.Split(':')[0]
  $color=switch($prefix){'priority'{'B60205'} 'effort'{'D4C5F9'} 'phase'{'1D76DB'} 'module'{'0E8A16'} 'platform'{'006B75'} default {'5319E7'}}
  $null=Api "repos/$repoFull/labels" 'POST' @{name=$label;color=$color;description="Ruffle $prefix classification"}
  Write-Output "Label $label"
 }
 $fieldSpecs=@(
  @{name='Priority';type='SINGLE_SELECT';options='P0,P1,P2'},
  @{name='Module';type='SINGLE_SELECT';options='app,data,security,events,registration,raffle,media,platform,ux,quality,release'},
  @{name='Phase';type='SINGLE_SELECT';options=($manifest.milestones.phaseLabel -join ',')},
  @{name='Effort';type='SINGLE_SELECT';options='S,M,L'},
  @{name='Estimate min (days)';type='NUMBER'},@{name='Estimate max (days)';type='NUMBER'},
  @{name='Work ID';type='TEXT'},@{name='Dependencies';type='TEXT'},@{name='Blocked reason';type='TEXT'}
 )
 $fields=GhJson @('project','field-list',"$($project.number)",'--owner',$manifest.owner,'--limit','100','--format','json')
 foreach($spec in $fieldSpecs){
  if($spec.name -in $fields.fields.name){continue}
  $arguments=@('project','field-create',"$($project.number)",'--owner',$manifest.owner,'--name',$spec.name,'--data-type',$spec.type,'--format','json')
  if($spec.options){$arguments+=@('--single-select-options',$spec.options)}
  $null=GhJson $arguments; Write-Output "Field $($spec.name)"
 }
 $fields=GhJson @('project','field-list',"$($project.number)",'--owner',$manifest.owner,'--limit','100','--format','json')
 $status=$fields.fields|Where-Object name -eq 'Status'
 $statusOptions=@('Backlog','Ready','In progress','Blocked','In review','Done')|ForEach-Object {
  $option=@{name=$_;description="Ruffle workflow: $_";color=if($_ -eq 'Done'){'GREEN'}elseif($_ -eq 'Blocked'){'RED'}else{'GRAY'}}
  $current=@($status.options|Where-Object name -eq $_)
  if($current.Count){$option.id=$current[0].id}
  $option
 }
 $null=Graph 'mutation($input:UpdateProjectV2FieldInput!){updateProjectV2Field(input:$input){projectV2Field{... on ProjectV2SingleSelectField{id name options{id name}}}}}' @{input=@{fieldId=$status.id;singleSelectOptions=@($statusOptions)}}
 @{repository=@{name=$repoFull;id=$repository.node_id;url=$repository.html_url};project=$project;milestones=$publishedMilestones}|ConvertTo-Json -Depth 12|Set-Content -LiteralPath (Join-Path $stateDir 'github-state.json') -Encoding utf8
 Write-Output "FOUNDATION COMPLETE: $($repository.html_url); $($project.url)"
 exit
}

$state=Get-Content -LiteralPath (Join-Path $stateDir 'github-state.json') -Raw|ConvertFrom-Json
$remoteIssues=@(Api "repos/$repoFull/issues?state=all&per_page=100" | Where-Object {-not $_.pull_request})
if($Stage -eq 'Issues'){
 $issueMap=@{}
 foreach($item in $manifest.workItems){
  $matching=@($remoteIssues|Where-Object {$_.title.StartsWith($item.id+' - ')})
  if($matching.Count -gt 1){throw "Duplicate issue ID: $($item.id)"}
  if($matching.Count){$issueMap[$item.workPackage]=$matching[0];Write-Output "Existing $($item.id) -> #$($matching[0].number)";continue}
  $dependencyLines=if($item.dependsOn.Count){@($item.dependsOn|ForEach-Object {
   if(-not $issueMap.ContainsKey($_)){throw "Missing predecessor $_"}
   "- #$($issueMap[$_].number) — $_"
  })}else{@('No predecessor; initially Ready.')}
  $criteria=@("- [ ] $($item.summary)")
  $extra=switch($item.workPackage){
   'WP01' {'Record exact SDK/build versions and actual Tab S10+ firmware/device baseline; verify ADB and an installed minimal release build.';'Document macOS/Xcode and physical iPad availability; do not claim iOS validation from an Android build.'}
   'WP03' {'Demonstrate seek, cancellation, Flutter overlay and background/resume using encrypted DB chunks without an app-owned persistent plaintext file.';'Record byte-read latency, bounded buffer/peak-memory behaviour and the feasibility recommendation before the larger media implementation.'}
   'WP05' {'Test supported, denied and manual capability paths on the actual One UI version; preserve user settings outside app-owned changes.';'Publish a capability/restoration matrix covering Stop and abnormal termination limitations.'}
   'WP06' {'Wire testable domain/application/infrastructure boundaries, typed errors, Riverpod and guarded routing; no widget can write database rows directly.';'Pin the proven Flutter/native dependency set and reproduce a clean build.'}
   'WP26' {'Link both physical Android and iPad acceptance evidence; record unresolved limitations without declaring untested capabilities complete.';'Consolidate licences, build/schema/device manifests, ADRs and the local-data retention/recovery handover.'}
   default {}
  }
  foreach($text in $extra){$criteria+="- [ ] $text"}
  foreach($ac in $item.acceptance){$criteria+="- [ ] **$($ac.id), within this package's scope:** $($ac.text)"}
  $bodyLines=@(
   '## Approved work','',
   "**Work ID:** $($item.id) · **Package:** $($item.workPackage) · **Milestone:** $($item.milestoneId)",'',
   $item.summary,'','## Acceptance criteria',''
  )+$criteria+@(
   '','## Dependencies',''
  )+$dependencyLines+@(
   '','## Priority and estimate','',
   "Priority **$($item.priority)**; effort **$($item.effort)**; **$($item.estimateMin)–$($item.estimateMax) focused engineering days**; platform **$($item.platform)**. No calendar due date is promised.",'',
   '## Design references','',
   '- [Approved implementation plan](https://github.com/4digit314/Ruffle/blob/main/Research/Architecture/Ruffle-Implementation-Plan-v1.2.md)',
   '- [Technical design and UX](https://github.com/4digit314/Ruffle/blob/main/Research/Architecture/Ruffle-Technical-Design-v1.2.md)',
   '- [Milestone project plan](https://github.com/4digit314/Ruffle/blob/main/Research/Planning/Ruffle-Milestone-Project-Plan-v1.0.md)','',
   '## Completion evidence','',
   'Record code/build revision, exact device/OS when relevant, targeted test or experiment results and material limitations. Use synthetic fixtures; never publish signing keys, database secrets or real guest information. No winner/reset behaviour may bypass the approved persistence rules.',
   '',
   'An issue is Done only after its scoped acceptance evidence passes. Associated end-to-end criteria may be completed across several linked packages; an early feasibility issue does not assert full application parity. Publishing this issue is project setup, not implementation completion.'
  )
  $milestone=@($state.milestones|Where-Object id -eq $item.milestoneId)[0]
  $issue=Api "repos/$repoFull/issues" 'POST' @{title=$item.title;body=($bodyLines -join "`n");labels=@($item.labels);milestone=$milestone.number}
  $issueMap[$item.workPackage]=$issue
  Write-Output "Created $($item.id) -> #$($issue.number)"
 }
 $issueMap|ConvertTo-Json -Depth 15|Set-Content -LiteralPath (Join-Path $stateDir 'issues.json') -Encoding utf8
 Write-Output 'ISSUES COMPLETE'
 exit
}
$issueMap=@{}
foreach($item in $manifest.workItems){
 $matches=@($remoteIssues|Where-Object {$_.title.StartsWith($item.id+' - ')})
 if($matches.Count -ne 1){throw "Expected exactly one issue for $($item.id); found $($matches.Count)"}
 $issueMap[$item.workPackage]=$matches[0]
}
if($Stage -eq 'Tracking'){
 $fields=GhJson @('project','field-list',"$($state.project.number)",'--owner',$manifest.owner,'--limit','100','--format','json')
 $fieldMap=@{};foreach($field in $fields.fields){$fieldMap[$field.name]=$field}
 $existingItems=GhJson @('project','item-list',"$($state.project.number)",'--owner',$manifest.owner,'--limit','100','--format','json')
 $projectItems=@{}
 foreach($item in $manifest.workItems){
  $issue=$issueMap[$item.workPackage]
  $existing=@($existingItems.items|Where-Object {$_.content.url -eq $issue.html_url})
  $projectItem=if($existing.Count){$existing[0]}else{GhJson @('project','item-add',"$($state.project.number)",'--owner',$manifest.owner,'--url',$issue.html_url,'--format','json')}
  $projectItems[$item.workPackage]=$projectItem.id
  $values=@(
   @{field='Status';select=if($item.dependsOn.Count){'Backlog'}else{'Ready'}},
   @{field='Priority';select=$item.priority},@{field='Module';select=$item.module},@{field='Phase';select=$item.phaseLabel},@{field='Effort';select=$item.effort},
   @{field='Estimate min (days)';number=$item.estimateMin},@{field='Estimate max (days)';number=$item.estimateMax},
   @{field='Work ID';text=$item.id},@{field='Dependencies';text=if($item.dependsOn.Count){($item.dependsOn|ForEach-Object {"#$($issueMap[$_].number)"})-join ', '}else{'None'}}
  )
  $calls=[System.Collections.Generic.List[string]]::new();$variables=@{};$declarations=[System.Collections.Generic.List[string]]::new();$index=0
  foreach($value in $values){
   $name="v$index";$declarations.Add(('${0}:UpdateProjectV2ItemFieldValueInput!' -f $name))
   $fieldValue=if($value.ContainsKey('select')){ $option=$fieldMap[$value.field].options|Where-Object name -eq $value.select; if(-not $option){throw "Missing option $($value.select)"}; @{singleSelectOptionId=$option.id} }elseif($value.ContainsKey('number')){@{number=$value.number}}else{@{text=$value.text}}
   $variables[$name]=@{projectId=$state.project.id;itemId=$projectItem.id;fieldId=$fieldMap[$value.field].id;value=$fieldValue}
   $calls.Add(('{0}:updateProjectV2ItemFieldValue(input:${0}){{projectV2Item{{id}}}}' -f $name));$index++
  }
  $query='mutation('+($declarations -join ',')+'){'+($calls -join ' ')+'}'
  $null=Graph $query $variables
  Write-Output "Project fields $($item.id) -> #$($issue.number)"
  $existingDeps=@(Api "repos/$repoFull/issues/$($issue.number)/dependencies/blocked_by?per_page=100")
  foreach($dep in $item.dependsOn){
   $blocking=$issueMap[$dep]
   if($blocking.id -notin $existingDeps.id){$null=Api "repos/$repoFull/issues/$($issue.number)/dependencies/blocked_by" 'POST' @{issue_id=$blocking.id}}
  }
  Write-Output "Native dependencies $($item.id): $($item.dependsOn.Count)"
 }
 $projectItems|ConvertTo-Json|Set-Content -LiteralPath (Join-Path $stateDir 'project-items.json') -Encoding utf8
 Write-Output 'TRACKING COMPLETE'
 exit
}
if($Stage -eq 'Verify'){
 $projectItems=GhJson @('project','item-list',"$($state.project.number)",'--owner',$manifest.owner,'--limit','100','--format','json')
 if($projectItems.totalCount -ne 26){throw "Project item count $($projectItems.totalCount), expected 26"}
 $projectSnapshot=Graph 'query($id:ID!){node(id:$id){... on ProjectV2{title public shortDescription readme repositories(first:100){nodes{nameWithOwner}} fields(first:100){totalCount} views(first:50){nodes{name layout number filter}} items(first:100){nodes{id content{... on Issue{number url}} fieldValues(first:30){nodes{... on ProjectV2ItemFieldTextValue{text field{... on ProjectV2FieldCommon{name}}} ... on ProjectV2ItemFieldNumberValue{number field{... on ProjectV2FieldCommon{name}}} ... on ProjectV2ItemFieldSingleSelectValue{name field{... on ProjectV2FieldCommon{name}}}}}}}}}}' @{id=$state.project.id}
 $projectSnapshot|ConvertTo-Json -Depth 30|Set-Content -LiteralPath (Join-Path $stateDir 'verified-project.json') -Encoding utf8
 if($repoFull -notin $projectSnapshot.data.node.repositories.nodes.nameWithOwner){throw 'Repository not linked to project'}
 foreach($viewName in @('Delivery board','Prioritised work','Android pilot','iOS track')){if($viewName -notin $projectSnapshot.data.node.views.nodes.name){throw "Missing view $viewName"}}
 $depTotal=0
 foreach($item in $manifest.workItems){
  $issue=$issueMap[$item.workPackage]
  if($issue.milestone.title -notlike "$($item.milestoneId) - *"){throw "Wrong milestone $($item.id)"}
  foreach($label in $item.labels){if($label -notin $issue.labels.name){throw "Missing $label on $($item.id)"}}
  $deps=@(Api "repos/$repoFull/issues/$($issue.number)/dependencies/blocked_by?per_page=100")
  $expected=@($item.dependsOn|ForEach-Object {$issueMap[$_].id})
  if($deps.Count -ne $expected.Count){throw "Dependency count mismatch $($item.id)"}
  foreach($id in $expected){if($id -notin $deps.id){throw "Missing dependency $($item.id)"}}
  $depTotal+=$deps.Count
  if($issue.html_url -notin $projectItems.items.content.url){throw "Missing project membership $($item.id)"}
  $node=@($projectSnapshot.data.node.items.nodes|Where-Object {$_.content.number -eq $issue.number})[0]
  $actualFields=@{}
  foreach($value in $node.fieldValues.nodes){
   if(-not $value.field){continue}
   $actualFields[$value.field.name]=if($null -ne $value.text){$value.text}elseif($null -ne $value.number){$value.number}else{$value.name}
  }
  $expectFields=@{'Work ID'=$item.id;Priority=$item.priority;Module=$item.module;Phase=$item.phaseLabel;Effort=$item.effort;'Estimate min (days)'=$item.estimateMin;'Estimate max (days)'=$item.estimateMax;Status=if($item.dependsOn.Count){'Backlog'}else{'Ready'};Dependencies=if($item.dependsOn.Count){($item.dependsOn|ForEach-Object {"#$($issueMap[$_].number)"})-join ', '}else{'None'}}
  foreach($name in $expectFields.Keys){if("$($actualFields[$name])" -ne "$($expectFields[$name])"){throw "Project field mismatch $($item.id): $name"}}
 }
 Write-Output "VERIFIED: 26 issues, 7 milestone mappings, labels, all planning field values, repository link, four configured views, 26 project memberships and $depTotal native blocking dependencies."
}
