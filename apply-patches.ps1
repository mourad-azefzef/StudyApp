# A lancer UNE FOIS depuis la racine study-app : .\apply-patches.ps1
# 1) la chaine de connexion vient de la configuration (Docker) ; 2) migrations appliquees au demarrage
$f = "backend\Api\Program.cs"
$c = Get-Content $f -Raw
$c = $c.Replace('o.UseNpgsql("Host=localhost;Database=study;Username=study;Password=study_dev")',
  'o.UseNpgsql(builder.Configuration.GetConnectionString("Default") ?? "Host=localhost;Database=study;Username=study;Password=study_dev")')
if ($c -notmatch "Database.MigrateAsync") {
  $c = $c.Replace('await ProgressService.SeedAsync(scope.ServiceProvider.GetRequiredService<AppDbContext>());',
  "var migDb = scope.ServiceProvider.GetRequiredService<AppDbContext>();`r`n    await migDb.Database.MigrateAsync();`r`n    await ProgressService.SeedAsync(migDb);")
}
Set-Content -Encoding UTF8 $f $c
Select-String -Path $f -Pattern "GetConnectionString","MigrateAsync"
