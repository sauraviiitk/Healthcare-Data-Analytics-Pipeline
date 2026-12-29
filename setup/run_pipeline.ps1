# Runs the whole pipeline once from this PC, without Airflow.
#   powershell -ExecutionPolicy Bypass -File setup\run_pipeline.ps1            (upload sample data + run)
#   powershell -ExecutionPolicy Bypass -File setup\run_pipeline.ps1 -SkipUpload
param([switch]$SkipUpload)
$root = Split-Path $PSScriptRoot
$bin  = "$HOME\.venvs\healthcare\Scripts"
Set-Location $root
Get-Content airflow\.env | Where-Object { $_ -match '^\s*[A-Z_]+=' } | ForEach-Object {
    $k, $v = $_ -split '=', 2
    Set-Item "env:$($k.Trim())" $v.Trim()
}
if ($env:SNOWFLAKE_ACCOUNT -like 'CHANGE_ME*' -or $env:SNOWFLAKE_USER -like 'CHANGE_ME*') {
    Write-Host 'Fill in SNOWFLAKE_ACCOUNT and SNOWFLAKE_USER in airflow\.env first.'; exit 1
}
$env:SNOWFLAKE_PRIVATE_KEY_PATH = "$root\airflow\keys\rsa_key.p8"   # .env holds the container path
$env:PYTHONUTF8 = '1'
$dbt = @('--profiles-dir', 'airflow\config')
function Invoke-Step($name, [scriptblock]$cmd) {
    Write-Host "`n=== $name"; & $cmd
    if ($LASTEXITCODE -ne 0) { Write-Host "FAILED: $name"; exit 1 }
}
Invoke-Step 'Connection check' { & "$bin\dbt.exe" debug @dbt }
if (-not $SkipUpload) { Invoke-Step 'Upload sample files' { & "$bin\python.exe" setup\upload_data.py } }
Invoke-Step 'Gatekeeper'       { & "$bin\python.exe" snowpark\gatekeeper.py }
Invoke-Step 'dbt packages'     { & "$bin\dbt.exe" deps @dbt }
Invoke-Step 'Seeds'            { & "$bin\dbt.exe" seed @dbt }
# "build" and not "run": dim_doctor_history needs the snapshot, which "run" never creates.
Invoke-Step 'Models, snapshot, tests' { & "$bin\dbt.exe" build --exclude-resource-type seed @dbt }
Write-Host "`nDone. See HEALTHCARE_DB.MARTS in Snowflake."
