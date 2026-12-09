[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$repoRoot=Split-Path $PSScriptRoot -Parent
$stateDir=Join-Path $repoRoot '.project-setup'
$state=Get-Content -LiteralPath (Join-Path $stateDir 'github-state.json') -Raw | ConvertFrom-Json
function Graph([string]$Query,$Variables=@{}) {
 $payloadPath=Join-Path $stateDir 'view-payload.json'
 @{query=$Query;variables=$Variables}|ConvertTo-Json -Depth 20|Set-Content -LiteralPath $payloadPath -Encoding utf8
 $result=& gh api graphql --input $payloadPath
 if($LASTEXITCODE -ne 0){throw 'Project view API failed'}
 ($result -join "`n")|ConvertFrom-Json
}
$data=Graph 'query($id:ID!){node(id:$id){... on ProjectV2{fields(first:100){nodes{... on ProjectV2FieldCommon{id name}}} views(first:50){nodes{id name layout number filter}}}}}' @{id=$state.project.id}
$fieldMap=@{};foreach($field in $data.data.node.fields.nodes){$fieldMap[$field.name]=$field.id}
$tableFields=@('Title','Work ID','Status','Priority','Module','Phase','Milestone','Effort','Estimate min (days)','Estimate max (days)','Dependencies','Blocked reason')|ForEach-Object {$fieldMap[$_]}
$boardFields=@('Title','Work ID','Priority','Module','Phase','Milestone','Effort','Dependencies')|ForEach-Object {$fieldMap[$_]}
$views=@(
 @{name='Delivery board';layout='BOARD_LAYOUT';filter='';fields=@($boardFields)},
 @{name='Prioritised work';layout='TABLE_LAYOUT';filter='';fields=@($tableFields)},
 @{name='Android pilot';layout='TABLE_LAYOUT';filter='-label:platform:ios -label:phase:ios-parity';fields=@($tableFields)},
 @{name='iOS track';layout='TABLE_LAYOUT';filter='label:platform:ios,phase:ios-parity';fields=@($tableFields)}
)
foreach($view in $views){
 $found=@($data.data.node.views.nodes|Where-Object name -eq $view.name)
 if($found.Count){$viewId=$found[0].id}else{
  $created=Graph 'mutation($input:CreateProjectV2ViewInput!){createProjectV2View(input:$input){projectV2View{id name layout number}}}' @{input=@{projectId=$state.project.id;name=$view.name;layout=$view.layout;configuration=@{visibleFieldIds=$view.fields}}}
  $viewId=$created.data.createProjectV2View.projectV2View.id
 }
 $null=Graph 'mutation($input:UpdateProjectV2ViewInput!){updateProjectV2View(input:$input){projectV2View{id name layout number filter}}}' @{input=@{viewId=$viewId;name=$view.name;layout=$view.layout;filter=$view.filter;configuration=@{visibleFieldIds=$view.fields}}}
 Write-Output "Configured view: $($view.name)"
}
$result=Graph 'query($id:ID!){node(id:$id){... on ProjectV2{views(first:50){nodes{id name layout number filter}}}}}' @{id=$state.project.id}
$result|ConvertTo-Json -Depth 20|Set-Content -LiteralPath (Join-Path $stateDir 'views.json') -Encoding utf8
